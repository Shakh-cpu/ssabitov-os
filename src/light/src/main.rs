// Light — браузер Ssabitov OS. Rust + GTK4 + WebKitGTK (системный движок, без Chromium и без Qt).
// Окно, вкладки и панели — нативный GTK; стартовая страница и внутренние страницы (light://…) — HTML из /usr/share/ssabitov/light.
use gtk4 as gtk;
use gtk::{gdk, gio, glib, prelude::*};
use serde::{Deserialize, Serialize};
use std::{cell::{Cell, RefCell}, path::{Path, PathBuf}, rc::{Rc, Weak}};
use webkit6::prelude::*;
use webkit6::{NetworkSession, UserContentManager, WebContext, WebView};

const VERSION: &str = "1.3";
const MAX_HIST: usize = 5000;

// ---------------------------------------------------------------- данные
#[derive(Serialize, Deserialize, Clone, Default)]
struct Link { title: String, url: String }
#[derive(Serialize, Deserialize, Clone, Default)]
struct Hist { title: String, url: String, t: i64 }
#[derive(Serialize, Deserialize, Clone, Default)]
struct Dl { name: String, path: String, url: String, size: u64, t: i64, state: String, progress: f64 }
#[derive(Serialize, Deserialize, Clone)]
#[serde(default)]
struct Cfg { engine: String, adblock: bool, restore: bool, weather: bool, city: String, lat: f64, lon: f64 }
impl Default for Cfg {
    fn default() -> Self { Cfg { engine: "google".into(), adblock: true, restore: false, weather: true, city: "Алматы".into(), lat: 43.24, lon: 76.89 } }
}
#[derive(Serialize, Deserialize, Default)]
#[serde(default)]
struct Data { cfg: Cfg, tiles: Vec<Link>, bookmarks: Vec<Link>, history: Vec<Hist>, downloads: Vec<Dl>, session: Vec<String>, fresh: bool }

fn default_tiles() -> Vec<Link> {
    [("YouTube", "https://www.youtube.com"), ("GitHub", "https://github.com"), ("ChatGPT", "https://chatgpt.com"),
     ("Figma", "https://www.figma.com"), ("Telegram", "https://web.telegram.org"), ("Spotify", "https://open.spotify.com")]
        .iter().map(|(t, u)| Link { title: t.to_string(), url: u.to_string() }).collect()
}

fn now() -> i64 { glib::real_time() / 1_000_000 }

// ---------------------------------------------------------------- окно
#[derive(Clone)]
struct Tab { view: WebView, rev: gtk::Revealer, bx: gtk::Box, icon: gtk::Image, spin: gtk::Spinner, label: gtk::Label, audio: gtk::Button }

struct Ui {
    win: gtk::ApplicationWindow, tabs_box: gtk::Box, stack: gtk::Stack,
    url: gtk::Entry, shield: gtk::Image, star: gtk::Image, back: gtk::Button, fwd: gtk::Button, reload: gtk::Button, prog: gtk::ProgressBar,
    side: Vec<(&'static str, gtk::Button, gtk::Image)>, chrome: Vec<gtk::Widget>,
    find_rev: gtk::Revealer, find_entry: gtk::Entry, find_count: gtk::Label,
    status_rev: gtk::Revealer, status_lbl: gtk::Label, toast_rev: gtk::Revealer, toast_lbl: gtk::Label,
    sugg: gtk::Popover, sugg_list: gtk::ListBox, sugg_urls: RefCell<Vec<String>>,
    tabs: RefCell<Vec<Tab>>, cur: RefCell<Option<WebView>>, closed: RefCell<Vec<String>>,
    data: RefCell<Data>, dirty: Cell<bool>, private: bool, lite: bool,
    session: NetworkSession, ucm: UserContentManager, ctx: WebContext, settings: webkit6::Settings,
    assets: PathBuf, store: PathBuf, toast_src: RefCell<Option<glib::SourceId>>, typing: Cell<bool>, fullscreen: Cell<bool>, maxed: Cell<bool>,
}
type U = Rc<Ui>;

fn icon(name: &str, px: i32) -> gtk::Image { let i = gtk::Image::from_icon_name(name); i.set_pixel_size(px); i }
fn btn(name: &str, px: i32, cls: &str, tip: &str) -> gtk::Button {
    let b = gtk::Button::new(); b.set_child(Some(&icon(name, px))); b.add_css_class(cls); b.set_focus_on_click(false); b.set_can_focus(false);
    if !tip.is_empty() { b.set_tooltip_text(Some(tip)); }
    b
}

fn assets_dir() -> PathBuf {
    std::env::var("LIGHT_ASSETS").map(PathBuf::from).unwrap_or_else(|_| PathBuf::from("/usr/share/ssabitov/light"))
}

fn main() -> glib::ExitCode {
    let mut args: Vec<String> = std::env::args().collect();
    let private = args.iter().any(|a| a == "--private");
    args.retain(|a| a != "--private");
    // лёгкий режим (слабое железо / ВМ): без GPU-композитинга и с меньшим кэшем
    let lite = std::env::var("SSABITOV_LITE").map(|v| v == "1").unwrap_or(false);
    let flags = if private { gio::ApplicationFlags::HANDLES_OPEN | gio::ApplicationFlags::NON_UNIQUE } else { gio::ApplicationFlags::HANDLES_OPEN };
    let app = gtk::Application::builder().application_id("org.ssabitov.Light").flags(flags).build();
    let ui: Rc<RefCell<Option<U>>> = Rc::new(RefCell::new(None));
    {
        let ui = ui.clone();
        app.connect_activate(move |app| { let u = get_or_build(app, &ui, private, lite); u.win.present(); if u.tabs.borrow().is_empty() { start_tabs(&u, vec![]); } });
    }
    {
        let ui = ui.clone();
        app.connect_open(move |app, files, _| {
            let urls: Vec<String> = files.iter().map(|f| {
                let s = f.uri().to_string();
                if s.starts_with("file://") { if let Some(p) = f.path() { if !p.exists() { return p.file_name().map(|n| n.to_string_lossy().to_string()).unwrap_or(s); } } }
                s
            }).collect();
            let fresh = ui.borrow().is_none();
            let u = get_or_build(app, &ui, private, lite);
            if fresh { start_tabs(&u, urls); } else { for x in urls { new_tab(&u, Some(&resolve(&u, &x)), true, None); } }
            u.win.present();
        });
    }
    app.run_with_args(&args)
}

fn get_or_build(app: &gtk::Application, cell: &Rc<RefCell<Option<U>>>, private: bool, lite: bool) -> U {
    if let Some(u) = cell.borrow().as_ref() { return u.clone(); }
    let u = build(app, private, lite);
    *cell.borrow_mut() = Some(u.clone());
    u
}

fn start_tabs(u: &U, urls: Vec<String>) {
    if !urls.is_empty() { for (i, x) in urls.iter().enumerate() { new_tab(u, Some(&resolve(u, x)), i == 0, None); } return; }
    let sess = { let d = u.data.borrow(); if d.cfg.restore && !u.private { d.session.clone() } else { vec![] } };
    if sess.is_empty() { new_tab(u, None, true, None); } else { for (i, x) in sess.iter().enumerate() { new_tab(u, Some(x), i == 0, None); } }
}

// ---------------------------------------------------------------- сборка окна
fn build(app: &gtk::Application, private: bool, lite: bool) -> U {
    let assets = assets_dir();
    let display = gdk::Display::default().expect("нет дисплея");
    let css = gtk::CssProvider::new(); css.load_from_path(assets.join("style.css"));
    #[allow(deprecated)]
    gtk::style_context_add_provider_for_display(&display, &css, gtk::STYLE_PROVIDER_PRIORITY_APPLICATION);
    gtk::IconTheme::for_display(&display).add_search_path(assets.join("icons"));
    if let Some(s) = gtk::Settings::default() {
        s.set_gtk_application_prefer_dark_theme(true);
        if lite { s.set_gtk_enable_animations(false); }
    }

    let store = glib::user_data_dir().join("light");
    let _ = std::fs::create_dir_all(&store);
    let mut data: Data = std::fs::read(store.join("state.json")).ok().and_then(|b| serde_json::from_slice(&b).ok()).unwrap_or_else(|| Data { fresh: true, ..Default::default() });
    if data.fresh || (data.tiles.is_empty() && data.bookmarks.is_empty() && data.history.is_empty()) { data.tiles = default_tiles(); data.fresh = false; }
    for d in data.downloads.iter_mut() { if d.state == "run" { d.state = "fail".into(); } }

    // движок
    let session = if private { NetworkSession::new_ephemeral() } else {
        let c = glib::user_cache_dir().join("light/web"); let d = store.join("web");
        NetworkSession::new(d.to_str(), c.to_str())
    };
    session.set_itp_enabled(true); // защита от межсайтового отслеживания
    if let Some(w) = session.website_data_manager() {
        unsafe { webkit6::ffi::webkit_website_data_manager_set_favicons_enabled(glib::translate::ToGlibPtr::to_glib_none(&w).0, 1); }
    }
    // потолок памяти WebKit: приближаясь к нему, движок сам сбрасывает кэши (≈1/6 оперативной памяти, от 256 до 1024 МБ)
    {
        let total = std::fs::read_to_string("/proc/meminfo").ok().and_then(|m| m.lines().next().and_then(|l| l.split_whitespace().nth(1).and_then(|v| v.parse::<u64>().ok()))).unwrap_or(4_000_000) / 1024;
        let mut mp = webkit6::MemoryPressureSettings::new();
        mp.set_memory_limit(((total / 6).clamp(256, 1024)) as u32);
        mp.set_poll_interval(5.0);
        NetworkSession::set_memory_pressure_settings(&mut mp);
    }
    let ctx = WebContext::new();
    ctx.set_cache_model(if lite { webkit6::CacheModel::DocumentBrowser } else { webkit6::CacheModel::WebBrowser });
    if let Some(sm) = ctx.security_manager() { sm.register_uri_scheme_as_secure("light"); sm.register_uri_scheme_as_cors_enabled("light"); }
    ctx.set_spell_checking_enabled(true);
    ctx.set_spell_checking_languages(&["ru_RU", "en_US"]);
    let ucm = UserContentManager::new();
    // тонкая полоса прокрутки справа — видна всегда, чтобы было понятно, что страницу можно листать
    ucm.add_style_sheet(&webkit6::UserStyleSheet::new(
        "::-webkit-scrollbar{width:9px;height:9px;background:transparent}::-webkit-scrollbar-track{background:transparent}\
         ::-webkit-scrollbar-thumb{background:rgba(140,150,185,.42);border-radius:9px;border:2px solid transparent;background-clip:padding-box;min-height:36px}\
         ::-webkit-scrollbar-thumb:hover{background:rgba(165,175,210,.7);background-clip:padding-box}::-webkit-scrollbar-corner{background:transparent}",
        webkit6::UserContentInjectedFrames::AllFrames, webkit6::UserStyleLevel::User, &[], &[]));
    let settings = webkit6::Settings::new();
    settings.set_enable_developer_extras(true);
    settings.set_enable_page_cache(false);            // страницы «Назад» не держим в памяти
    settings.set_enable_back_forward_navigation_gestures(true);
    settings.set_enable_smooth_scrolling(!lite);
    settings.set_javascript_can_open_windows_automatically(false);
    settings.set_enable_media_stream(true);
    settings.set_enable_webrtc(true);
    settings.set_media_playback_requires_user_gesture(false);
    if lite { settings.set_hardware_acceleration_policy(webkit6::HardwareAccelerationPolicy::Never); }

    // ---- полоса вкладок
    let win = gtk::ApplicationWindow::builder().application(app).title("Light").default_width(1360).default_height(860).decorated(false).build();
    if let Some((w, h)) = std::env::var("LIGHT_GEOMETRY").ok().and_then(|g| { let (a, b) = g.split_once('x')?; Some((a.parse().ok()?, b.parse().ok()?)) }) { win.set_default_size(w, h); }
    win.add_css_class("light"); if private { win.add_css_class("private"); }
    win.set_icon_name(Some("light"));
    let strip = gtk::Box::new(gtk::Orientation::Horizontal, 0); strip.add_css_class("strip");
    let logo = icon("lt-logo", 24); logo.add_css_class("logo"); strip.append(&logo);
    let tabs_box = gtk::Box::new(gtk::Orientation::Horizontal, 0); tabs_box.set_hexpand(false); strip.append(&tabs_box);
    let newtab = btn("lt-plus", 22, "newtab", "Новая вкладка  Ctrl+T"); newtab.set_valign(gtk::Align::Center); strip.append(&newtab);
    let spacer = gtk::Box::new(gtk::Orientation::Horizontal, 0); spacer.set_hexpand(true); strip.append(&spacer);
    let bmin = btn("lt-min", 24, "wb", ""); let bmax = btn("lt-max", 21, "wb", ""); let bclose = btn("lt-close", 24, "wb", ""); bclose.add_css_class("closewin");
    for b in [&bmin, &bmax, &bclose] { b.set_valign(gtk::Align::Start); strip.append(b); }
    let handle = gtk::WindowHandle::new(); handle.set_child(Some(&strip));

    // ---- панель инструментов
    let tb = gtk::Box::new(gtk::Orientation::Horizontal, 0); tb.add_css_class("toolbar");
    let back = btn("lt-back", 26, "tb", "Назад  Alt+←"); let fwd = btn("lt-forward", 26, "tb", "Вперёд  Alt+→"); let reload = btn("lt-reload", 25, "tb", "Обновить  F5");
    for b in [&back, &fwd, &reload] { b.set_valign(gtk::Align::Center); tb.append(b); }
    let url = gtk::Entry::new(); url.add_css_class("urlin"); url.set_hexpand(true); url.set_valign(gtk::Align::Center); url.set_has_frame(false);
    url.set_placeholder_text(Some("Поиск или адрес сайта"));
    url.set_input_hints(gtk::InputHints::NO_SPELLCHECK | gtk::InputHints::NO_EMOJI);
    let shield = icon("lt-shield", 29); let shield_b = gtk::Button::new(); shield_b.set_child(Some(&shield)); shield_b.add_css_class("pin"); shield_b.set_can_focus(false); shield_b.set_tooltip_text(Some("Сведения о сайте"));
    let star = icon("lt-star", 29); let star_b = gtk::Button::new(); star_b.set_child(Some(&star)); star_b.add_css_class("pin"); star_b.set_can_focus(false); star_b.set_tooltip_text(Some("Добавить в закладки  Ctrl+D"));
    let pill = gtk::Box::new(gtk::Orientation::Horizontal, 0); pill.add_css_class("url"); pill.set_hexpand(true); pill.set_valign(gtk::Align::Center);
    pill.append(&shield_b); pill.append(&url); pill.append(&star_b);
    { let u2 = url.clone(); let g = gtk::GestureClick::new(); g.connect_pressed(move |_, _, _, _| { if !u2.has_focus() { u2.grab_focus(); } }); pill.add_controller(g); }
    tb.append(&pill);
    let ext = gtk::MenuButton::new(); ext.set_child(Some(&icon("lt-puzzle", 25))); ext.add_css_class("tb"); ext.set_tooltip_text(Some("Защита и расширения")); ext.set_valign(gtk::Align::Center); ext.set_can_focus(false);
    let av = gtk::MenuButton::new(); av.set_child(Some(&icon(if private { "lt-avatar-private" } else { "lt-avatar" }, 36))); av.add_css_class("av"); av.set_tooltip_text(Some("Профиль")); av.set_valign(gtk::Align::Center); av.set_can_focus(false);
    let menu = gtk::MenuButton::new(); menu.set_child(Some(&icon("lt-dots", 25))); menu.add_css_class("tb"); menu.set_tooltip_text(Some("Меню")); menu.set_valign(gtk::Align::Center); menu.set_can_focus(false);
    for m in [&ext, &av, &menu] { m.set_always_show_arrow(false); tb.append(m); }
    // убираем стандартную подложку у MenuButton — оформляем внутреннюю кнопку
    for m in [&ext, &av, &menu] { if let Some(b) = m.first_child() { for c in ["tb", "av"] { if m.has_css_class(c) { b.add_css_class(c); } } } }
    let prog = gtk::ProgressBar::new(); prog.add_css_class("prog"); prog.set_valign(gtk::Align::End); prog.set_opacity(0.0); prog.set_can_target(false);
    let tbo = gtk::Overlay::new(); tbo.set_child(Some(&tb)); tbo.add_overlay(&prog);

    // ---- боковая панель
    let sideb = gtk::Box::new(gtk::Orientation::Vertical, 0); sideb.add_css_class("side");
    let mut side = vec![];
    for (k, ic, tip) in [("start", "lt-home", "Главная"), ("bookmarks", "lt-bookmark", "Закладки  Ctrl+Shift+O"), ("history", "lt-history", "История  Ctrl+H"), ("downloads", "lt-download", "Загрузки  Ctrl+J")] {
        let im = icon(ic, 26); let b = gtk::Button::new(); b.set_child(Some(&im)); b.set_tooltip_text(Some(tip)); b.set_can_focus(false);
        sideb.append(&b); side.push((k, b, im));
    }
    let sp2 = gtk::Box::new(gtk::Orientation::Vertical, 0); sp2.set_vexpand(true); sideb.append(&sp2);
    let gim = icon("lt-gear", 26); let gear = gtk::Button::new(); gear.set_child(Some(&gim)); gear.set_tooltip_text(Some("Настройки")); gear.set_can_focus(false);
    sideb.append(&gear); side.push(("settings", gear, gim));

    // ---- область страницы
    let stack = gtk::Stack::new(); stack.set_transition_type(gtk::StackTransitionType::Crossfade); stack.set_transition_duration(if lite { 0 } else { 140 });
    stack.set_hexpand(true); stack.set_vexpand(true);
    let content = gtk::Overlay::new(); content.add_css_class("content"); content.set_overflow(gtk::Overflow::Hidden); content.set_child(Some(&stack));
    // поиск по странице
    let fb = gtk::Box::new(gtk::Orientation::Horizontal, 2); fb.add_css_class("findbar");
    let find_entry = gtk::Entry::new(); find_entry.set_placeholder_text(Some("Найти на странице"));
    let find_count = gtk::Label::new(None);
    let fprev = btn("lt-up", 18, "f", "Назад  Shift+Enter"); let fnext = btn("lt-down", 18, "f", "Далее  Enter"); let fclose = btn("lt-close", 18, "f", "Закрыть  Esc");
    fb.append(&find_entry); fb.append(&find_count); fb.append(&fprev); fb.append(&fnext); fb.append(&fclose);
    let find_rev = gtk::Revealer::new(); find_rev.set_child(Some(&fb)); find_rev.set_transition_type(gtk::RevealerTransitionType::SlideDown); find_rev.set_transition_duration(200);
    find_rev.set_halign(gtk::Align::End); find_rev.set_valign(gtk::Align::Start); content.add_overlay(&find_rev);
    // адрес ссылки под курсором
    let status_lbl = gtk::Label::new(None); status_lbl.add_css_class("bubble"); status_lbl.set_ellipsize(gtk::pango::EllipsizeMode::Middle); status_lbl.set_max_width_chars(90);
    let status_rev = gtk::Revealer::new(); status_rev.set_child(Some(&status_lbl)); status_rev.set_transition_type(gtk::RevealerTransitionType::Crossfade); status_rev.set_transition_duration(150);
    status_rev.set_halign(gtk::Align::Start); status_rev.set_valign(gtk::Align::End); status_rev.set_can_target(false); content.add_overlay(&status_rev);
    // всплывающее сообщение
    let toast_lbl = gtk::Label::new(None); toast_lbl.add_css_class("toast");
    let toast_rev = gtk::Revealer::new(); toast_rev.set_child(Some(&toast_lbl)); toast_rev.set_transition_type(gtk::RevealerTransitionType::SlideUp); toast_rev.set_transition_duration(220);
    toast_rev.set_halign(gtk::Align::Center); toast_rev.set_valign(gtk::Align::End); toast_rev.set_can_target(false); content.add_overlay(&toast_rev);

    let body = gtk::Box::new(gtk::Orientation::Horizontal, 0); body.append(&sideb); body.append(&content); body.set_vexpand(true);
    let root = gtk::Box::new(gtk::Orientation::Vertical, 0); root.append(&handle); root.append(&tbo); root.append(&body);
    win.set_child(Some(&root));

    // подсказки адресной строки
    let sugg_list = gtk::ListBox::new(); sugg_list.set_selection_mode(gtk::SelectionMode::Single); sugg_list.set_activate_on_single_click(true);
    let sugg = gtk::Popover::new(); sugg.add_css_class("sugg"); sugg.set_child(Some(&sugg_list)); sugg.set_autohide(false); sugg.set_has_arrow(false);
    sugg.set_position(gtk::PositionType::Bottom); sugg.set_can_focus(false); sugg.set_parent(&pill);

    let u: U = Rc::new(Ui {
        win: win.clone(), tabs_box, stack, url: url.clone(), shield: shield.clone(), star: star.clone(), back: back.clone(), fwd: fwd.clone(), reload: reload.clone(), prog, side,
        chrome: vec![handle.upcast(), tbo.upcast(), sideb.upcast()],
        find_rev, find_entry: find_entry.clone(), find_count, status_rev, status_lbl, toast_rev, toast_lbl,
        sugg, sugg_list: sugg_list.clone(), sugg_urls: RefCell::new(vec![]),
        tabs: RefCell::new(vec![]), cur: RefCell::new(None), closed: RefCell::new(vec![]),
        data: RefCell::new(data), dirty: Cell::new(false), private, lite,
        session: session.clone(), ucm, ctx: ctx.clone(), settings, assets, store, toast_src: RefCell::new(None), typing: Cell::new(false), fullscreen: Cell::new(false), maxed: Cell::new(false),
    });
    let w: Weak<Ui> = Rc::downgrade(&u);

    // light:// — стартовая и внутренние страницы + API для них
    { let w = w.clone(); ctx.register_uri_scheme("light", move |req| { if let Some(u) = w.upgrade() { scheme(&u, req); } }); }
    { let w = w.clone(); session.connect_download_started(move |_, d| { if let Some(u) = w.upgrade() { download(&u, d); } }); }
    apply_adblock(&u);
    for t in u.data.borrow().tiles.iter() { if let Some(h) = glib::Uri::parse(&t.url, glib::UriFlags::NONE).ok().and_then(|x| x.host()) { let h = h.to_string(); let _ = icon_for(h.trim_start_matches("www.")); } }

    // кнопки окна
    { let w = w.clone(); bmin.connect_clicked(move |_| if let Some(u) = w.upgrade() { winctl(&u, "min"); }); }
    { let w = w.clone(); let bmax2 = bmax.clone(); bmax.connect_clicked(move |_| if let Some(u) = w.upgrade() { let m = !u.maxed.get(); u.maxed.set(m); bmax2.set_child(Some(&icon(if m { "lt-restore" } else { "lt-max" }, 21))); winctl(&u, "toggle"); }); }
    { let w = w.clone(); bclose.connect_clicked(move |_| if let Some(u) = w.upgrade() { u.win.close(); }); }
    { let bmax = bmax.clone(); win.connect_maximized_notify(move |win| { bmax.set_child(Some(&icon(if win.is_maximized() { "lt-restore" } else { "lt-max" }, 21))); }); }
    { let w = w.clone(); win.connect_default_width_notify(move |_| if let Some(u) = w.upgrade() { layout_tabs(&u); }); }
    { let w = w.clone(); newtab.connect_clicked(move |_| if let Some(u) = w.upgrade() { new_tab(&u, None, true, None); }); }
    { let w = w.clone(); back.connect_clicked(move |_| if let Some(v) = w.upgrade().and_then(|u| cur(&u)) { v.go_back(); }); }
    { let w = w.clone(); fwd.connect_clicked(move |_| if let Some(v) = w.upgrade().and_then(|u| cur(&u)) { v.go_forward(); }); }
    { let w = w.clone(); reload.connect_clicked(move |_| if let Some(v) = w.upgrade().and_then(|u| cur(&u)) { if v.is_loading() { v.stop_loading(); } else { v.reload(); } }); }
    for (k, b, _) in u.side.iter() {
        let w = w.clone(); let k = *k;
        b.connect_clicked(move |_| if let Some(u) = w.upgrade() { if let Some(v) = cur(&u) { v.load_uri(&format!("light://{k}")); } });
    }

    // адресная строка
    { let w = w.clone(); url.connect_activate(move |e| if let Some(u) = w.upgrade() {
        let sel = u.sugg_list.selected_row().map(|r| r.index() as usize);
        let target = sel.and_then(|i| u.sugg_urls.borrow().get(i).cloned()).unwrap_or_else(|| resolve(&u, &e.text()));
        u.sugg.popdown(); u.typing.set(false);
        if let Some(v) = cur(&u) { v.load_uri(&target); v.grab_focus(); }
    }); }
    { let w = w.clone(); star_b.connect_clicked(move |b| if let Some(u) = w.upgrade() { toggle_bookmark(&u); pulse(b); }); }
    { let w = w.clone(); shield_b.connect_clicked(move |_| if let Some(u) = w.upgrade() { site_info(&u); }); }
    { let w = w.clone(); url.connect_changed(move |e| if let Some(u) = w.upgrade() { if e.has_focus() || e.first_child().map(|c| c.has_focus()).unwrap_or(false) { u.typing.set(true); suggest(&u, &e.text()); } }); }
    { let w = w.clone(); sugg_list.connect_row_activated(move |_, row| if let Some(u) = w.upgrade() {
        let t = u.sugg_urls.borrow().get(row.index() as usize).cloned(); u.sugg.popdown(); u.typing.set(false);
        if let (Some(t), Some(v)) = (t, cur(&u)) { v.load_uri(&t); v.grab_focus(); }
    }); }
    {
        let fc = gtk::EventControllerFocus::new();
        let w1 = w.clone(); fc.connect_enter(move |_| if let Some(u) = w1.upgrade() { let e = u.url.clone(); glib::idle_add_local_once(move || e.select_region(0, -1)); });
        let w2 = w.clone(); fc.connect_leave(move |_| if let Some(u) = w2.upgrade() { u.typing.set(false); let u2 = u.clone(); glib::timeout_add_local_once(std::time::Duration::from_millis(150), move || { u2.sugg.popdown(); }); sync(&u); });
        url.add_controller(fc);
        let kc = gtk::EventControllerKey::new();
        let w3 = w.clone();
        kc.connect_key_pressed(move |_, key, _, _| {
            let Some(u) = w3.upgrade() else { return glib::Propagation::Proceed };
            let n = u.sugg_urls.borrow().len() as i32;
            let i = u.sugg_list.selected_row().map(|r| r.index()).unwrap_or(-1);
            match key {
                gdk::Key::Down if u.sugg.is_visible() && n > 0 => { u.sugg_list.select_row(u.sugg_list.row_at_index((i + 1).min(n - 1)).as_ref()); glib::Propagation::Stop }
                gdk::Key::Up if u.sugg.is_visible() && n > 0 => { if i <= 0 { u.sugg_list.unselect_all(); } else { u.sugg_list.select_row(u.sugg_list.row_at_index(i - 1).as_ref()); } glib::Propagation::Stop }
                gdk::Key::Escape => { u.sugg.popdown(); u.typing.set(false); sync(&u); if let Some(v) = cur(&u) { v.grab_focus(); } glib::Propagation::Stop }
                _ => glib::Propagation::Proceed,
            }
        });
        url.add_controller(kc);
    }

    // поиск по странице
    { let w = w.clone(); find_entry.connect_changed(move |e| if let Some(u) = w.upgrade() { find(&u, &e.text(), 0); }); }
    { let w = w.clone(); find_entry.connect_activate(move |e| if let Some(u) = w.upgrade() { find(&u, &e.text(), 1); }); }
    { let w = w.clone(); fnext.connect_clicked(move |_| if let Some(u) = w.upgrade() { let t = u.find_entry.text(); find(&u, &t, 1); }); }
    { let w = w.clone(); fprev.connect_clicked(move |_| if let Some(u) = w.upgrade() { let t = u.find_entry.text(); find(&u, &t, -1); }); }
    { let w = w.clone(); fclose.connect_clicked(move |_| if let Some(u) = w.upgrade() { close_find(&u); }); }
    {
        let kc = gtk::EventControllerKey::new(); let w = w.clone();
        kc.connect_key_pressed(move |_, key, _, st| {
            let Some(u) = w.upgrade() else { return glib::Propagation::Proceed };
            match key { gdk::Key::Escape => { close_find(&u); glib::Propagation::Stop }
                gdk::Key::Return | gdk::Key::KP_Enter if st.contains(gdk::ModifierType::SHIFT_MASK) => { let t = u.find_entry.text(); find(&u, &t, -1); glib::Propagation::Stop }
                _ => glib::Propagation::Proceed }
        });
        find_entry.add_controller(kc);
    }

    // меню
    menus(&u, &ext, &av, &menu);
    actions(&u);
    shortcuts(&u);

    { let w = w.clone(); win.connect_close_request(move |_| { if let Some(u) = w.upgrade() { save_session(&u); save_now(&u); } glib::Propagation::Proceed }); }
    u
}

// короткая «пружинка» при нажатии (звезда закладки)
fn pulse(b: &gtk::Button) {
    b.add_css_class("pulse"); let b = b.clone();
    glib::timeout_add_local_once(std::time::Duration::from_millis(260), move || b.remove_css_class("pulse"));
}

fn winctl(u: &U, what: &str) {
    if glib::find_program_in_path("ssabitov-winctl").is_some() {
        let _ = std::process::Command::new("ssabitov-winctl").arg(what).arg(u.win.title().map(|t| t.to_string()).unwrap_or_default()).spawn();
    } else {
        match what { "min" => u.win.minimize(), "max" | "toggle" => u.win.maximize(), _ => u.win.unmaximize() }
    }
}

// ---------------------------------------------------------------- вкладки
fn cur(u: &U) -> Option<WebView> { u.cur.borrow().clone() }
fn tab_of(u: &U, v: &WebView) -> Option<Tab> { u.tabs.borrow().iter().find(|t| &t.view == v).cloned() }
fn index_of(u: &U, v: &WebView) -> Option<usize> { u.tabs.borrow().iter().position(|t| &t.view == v) }

fn new_tab(u: &U, uri: Option<&str>, focus: bool, related: Option<&WebView>) -> WebView {
    let view: WebView = match related {
        Some(r) => WebView::builder().related_view(r).build(),
        None => WebView::builder().network_session(&u.session).web_context(&u.ctx).user_content_manager(&u.ucm).settings(&u.settings).build(),
    };
    view.set_hexpand(true); view.set_vexpand(true);
    view.set_background_color(&gdk::RGBA::new(1.0, 1.0, 1.0, 1.0));

    // виджет вкладки
    let bx = gtk::Box::new(gtk::Orientation::Horizontal, 0); bx.add_css_class("tab"); bx.set_hexpand(false);
    let ic = icon("lt-logo", 18); ic.add_css_class("tabicon");
    let spin = gtk::Spinner::new(); spin.set_visible(false); spin.set_size_request(18, 18);
    let label = gtk::Label::new(Some("Новая вкладка")); label.add_css_class("title"); label.set_xalign(0.0); label.set_hexpand(true); label.set_ellipsize(gtk::pango::EllipsizeMode::End);
    let audio = btn("lt-volume", 16, "audio", "Выключить звук"); audio.set_visible(false); audio.set_valign(gtk::Align::Center);
    let close = btn("lt-close-tab", 16, "close", "Закрыть вкладку  Ctrl+W"); close.set_valign(gtk::Align::Center);
    let sep = gtk::Box::new(gtk::Orientation::Vertical, 0); sep.add_css_class("sep");
    bx.append(&ic); bx.append(&spin); bx.append(&label); bx.append(&audio); bx.append(&close); bx.append(&sep);
    let rev = gtk::Revealer::new(); rev.set_hexpand(false); rev.set_transition_type(gtk::RevealerTransitionType::SlideRight); rev.set_transition_duration(if u.lite { 0 } else { 170 }); rev.set_child(Some(&bx));
    let tab = Tab { view: view.clone(), rev: rev.clone(), bx: bx.clone(), icon: ic, spin, label, audio: audio.clone() };

    // вставка рядом с текущей (как в Chrome для ссылок) или в конец
    let pos = if related.is_some() { cur(u).and_then(|c| index_of(u, &c)).map(|i| i + 1) } else { None };
    {
        let mut tabs = u.tabs.borrow_mut();
        let at = pos.unwrap_or(tabs.len()).min(tabs.len());
        let sibling = if at == 0 { None } else { Some(tabs[at - 1].rev.clone()) };
        u.tabs_box.insert_child_after(&rev, sibling.as_ref());
        tabs.insert(at, tab.clone());
    }
    u.stack.add_child(&view);
    rev.set_reveal_child(true);
    layout_tabs(u);

    let w = Rc::downgrade(u);
    // клики по вкладке: левая — выбрать, средняя — закрыть, правая — меню
    let g = gtk::GestureClick::new(); g.set_button(0);
    { let w = w.clone(); let v = view.clone(); g.connect_pressed(move |g, n, x, y| if let Some(u) = w.upgrade() {
        match g.current_button() { 2 => close_tab(&u, &v), 3 => tab_menu(&u, &v, x, y), _ => { if n == 2 { /* двойной клик — ничего */ } select(&u, &v); } }
    }); }
    bx.add_controller(g);
    { let w = w.clone(); let v = view.clone(); close.connect_clicked(move |_| if let Some(u) = w.upgrade() { close_tab(&u, &v); }); }
    { let v = view.clone(); audio.connect_clicked(move |b| { let m = !v.is_muted(); v.set_is_muted(m); b.set_child(Some(&icon(if m { "lt-mute" } else { "lt-volume" }, 16))); }); }

    // события страницы
    { let w = w.clone(); view.connect_title_notify(move |v| if let Some(u) = w.upgrade() { on_title(&u, v); }); }
    { let w = w.clone(); view.connect_uri_notify(move |v| if let Some(u) = w.upgrade() { if is_cur(&u, v) { sync(&u); } }); }
    { let w = w.clone(); view.connect_favicon_notify(move |v| if let Some(u) = w.upgrade() { on_icon(&u, v); }); }
    { let w = w.clone(); view.connect_is_loading_notify(move |v| if let Some(u) = w.upgrade() {
        if let Some(t) = tab_of(&u, v) { let l = v.is_loading(); t.spin.set_visible(l); t.spin.set_spinning(l); t.icon.set_visible(!l); }
        if is_cur(&u, v) { sync(&u); }
    }); }
    { let w = w.clone(); view.connect_estimated_load_progress_notify(move |v| if let Some(u) = w.upgrade() { if is_cur(&u, v) { progress(&u, v); } }); }
    { let w = w.clone(); view.connect_is_playing_audio_notify(move |v| if let Some(u) = w.upgrade() { if let Some(t) = tab_of(&u, v) { t.audio.set_visible(v.is_playing_audio() || v.is_muted()); } }); }
    { let w = w.clone(); view.connect_load_changed(move |v, ev| if let Some(u) = w.upgrade() {
        if ev == webkit6::LoadEvent::Committed { on_icon(&u, v); }
        if ev == webkit6::LoadEvent::Finished { record_history(&u, v); }
        if is_cur(&u, v) { sync(&u); }
    }); }
    { let w = w.clone(); view.connect_load_failed(move |v, _, uri, err| {
        let Some(u) = w.upgrade() else { return false };
        if err.matches(webkit6::NetworkError::Cancelled) || err.matches(webkit6::PolicyError::FrameLoadInterruptedByPolicyChange) { return false; }
        v.load_alternate_html(&error_page(&u, uri, &err.to_string()), uri, None); true
    }); }
    { let w = w.clone(); view.connect_load_failed_with_tls_errors(move |v, uri, _, _| {
        let Some(u) = w.upgrade() else { return false };
        v.load_alternate_html(&error_page(&u, uri, "Сертификат сайта недействителен — соединение может быть небезопасным."), uri, None); true
    }); }
    { let w = w.clone(); view.connect_decide_policy(move |v, d, ty| { let Some(u) = w.upgrade() else { return false }; policy(&u, v, d, ty) }); }
    { let w = w.clone(); view.connect_create(move |v, _| { let u = w.upgrade()?; Some(new_tab(&u, None, true, Some(v)).upcast()) }); }
    { let w = w.clone(); view.connect_close(move |v| if let Some(u) = w.upgrade() { close_tab(&u, v); }); }
    { let w = w.clone(); view.connect_mouse_target_changed(move |_, hit, _| if let Some(u) = w.upgrade() {
        if hit.context_is_link() { if let Some(l) = hit.link_uri() { u.status_lbl.set_text(&l); u.status_rev.set_reveal_child(true); return; } }
        u.status_rev.set_reveal_child(false);
    }); }
    { let w = w.clone(); view.connect_permission_request(move |v, req| { let Some(u) = w.upgrade() else { return false }; permission(&u, v, req); true }); }
    { let w = w.clone(); view.connect_enter_fullscreen(move |_| { if let Some(u) = w.upgrade() { set_fullscreen(&u, true); } false }); }
    { let w = w.clone(); view.connect_leave_fullscreen(move |_| { if let Some(u) = w.upgrade() { set_fullscreen(&u, false); } false }); }

    if related.is_none() { view.load_uri(uri.unwrap_or("light://start")); }
    if focus { select(u, &view); } else { refresh_tabs(u); }
    view
}

fn is_cur(u: &U, v: &WebView) -> bool { u.cur.borrow().as_ref() == Some(v) }

fn select(u: &U, v: &WebView) {
    *u.cur.borrow_mut() = Some(v.clone());
    u.stack.set_visible_child(v);
    refresh_tabs(u);
    close_find(u);
    sync(u); progress(u, v);
    v.grab_focus();
}

fn refresh_tabs(u: &U) {
    let tabs = u.tabs.borrow(); let c = cur(u);
    let ai = c.as_ref().and_then(|c| tabs.iter().position(|t| &t.view == c));
    for (i, t) in tabs.iter().enumerate() {
        let a = Some(i) == ai;
        if a { t.bx.add_css_class("active"); } else { t.bx.remove_css_class("active"); }
        // разделитель у неактивных вкладок, кроме соседней слева с активной и последней
        let ns = a || Some(i + 1) == ai || i + 1 == tabs.len();
        if ns { t.bx.add_css_class("nosep"); } else { t.bx.remove_css_class("nosep"); }
    }
}

fn layout_tabs(u: &U) {
    let n = u.tabs.borrow().len().max(1) as i32;
    let ww = if u.win.width() > 0 { u.win.width() } else { u.win.default_width() };
    let avail = ww - 72 - 60 - 180;
    let w = (avail / n).clamp(64, 258);
    for t in u.tabs.borrow().iter() { t.bx.set_size_request(w, -1); t.label.set_visible(w > 90); }
}

fn close_tab(u: &U, v: &WebView) {
    let Some(i) = index_of(u, v) else { return };
    if let Some(s) = v.uri() { if !s.starts_with("light://start") { u.closed.borrow_mut().push(s.to_string()); } }
    let t = u.tabs.borrow_mut().remove(i);
    let n = u.tabs.borrow().len();
    if n == 0 { save_session(u); save_now(u); u.win.close(); return; }
    if is_cur(u, v) { let next = u.tabs.borrow()[i.min(n - 1)].view.clone(); select(u, &next); }
    t.rev.set_reveal_child(false);
    let (bx, rev, view, stack) = (u.tabs_box.clone(), t.rev.clone(), t.view.clone(), u.stack.clone());
    view.try_close();
    glib::timeout_add_local_once(std::time::Duration::from_millis(if u.lite { 0 } else { 190 }), move || { bx.remove(&rev); stack.remove(&view); });
    layout_tabs(u); refresh_tabs(u);
}

fn tab_menu(u: &U, v: &WebView, x: f64, y: f64) {
    let Some(t) = tab_of(u, v) else { return };
    let m = gio::Menu::new();
    let s1 = gio::Menu::new(); s1.append(Some("Новая вкладка справа"), Some("tab.new")); s1.append(Some("Обновить"), Some("tab.reload")); s1.append(Some("Дублировать"), Some("tab.dup"));
    s1.append(Some(if v.is_muted() { "Включить звук" } else { "Выключить звук" }), Some("tab.mute"));
    let s2 = gio::Menu::new(); s2.append(Some("Закрыть вкладку"), Some("tab.close")); s2.append(Some("Закрыть другие вкладки"), Some("tab.others")); s2.append(Some("Закрыть вкладки справа"), Some("tab.right"));
    m.append_section(None, &s1); m.append_section(None, &s2);
    let ag = gio::SimpleActionGroup::new();
    let mk = |name: &str, f: Box<dyn Fn(&U, &WebView)>| { let a = gio::SimpleAction::new(name, None); let w = Rc::downgrade(u); let v = v.clone(); a.connect_activate(move |_, _| if let Some(u) = w.upgrade() { f(&u, &v) }); ag.add_action(&a); };
    mk("new", Box::new(|u, v| { let nv = new_tab(u, None, true, None); if let (Some(a), Some(b)) = (index_of(u, v), index_of(u, &nv)) { move_tab(u, b, a + 1); } }));
    mk("reload", Box::new(|_, v| v.reload()));
    mk("dup", Box::new(|u, v| { if let Some(s) = v.uri() { new_tab(u, Some(&s), true, None); } }));
    mk("mute", Box::new(|u, v| { v.set_is_muted(!v.is_muted()); if let Some(t) = tab_of(u, v) { t.audio.set_visible(v.is_playing_audio() || v.is_muted()); t.audio.set_child(Some(&icon(if v.is_muted() { "lt-mute" } else { "lt-volume" }, 16))); } }));
    mk("close", Box::new(|u, v| close_tab(u, v)));
    mk("others", Box::new(|u, v| { let all: Vec<WebView> = u.tabs.borrow().iter().map(|t| t.view.clone()).filter(|x| x != v).collect(); for x in all { close_tab(u, &x); } }));
    mk("right", Box::new(|u, v| { if let Some(i) = index_of(u, v) { let r: Vec<WebView> = u.tabs.borrow().iter().skip(i + 1).map(|t| t.view.clone()).collect(); for x in r { close_tab(u, &x); } } }));
    t.bx.insert_action_group("tab", Some(&ag));
    let p = gtk::PopoverMenu::from_model(Some(&m)); p.add_css_class("menu"); p.set_has_arrow(false); p.set_parent(&t.bx);
    p.set_pointing_to(Some(&gdk::Rectangle::new(x as i32, y as i32, 1, 1)));
    p.connect_closed(|p| { let p = p.clone(); glib::idle_add_local_once(move || p.unparent()); });
    p.popup();
}

fn move_tab(u: &U, from: usize, to: usize) {
    let mut tabs = u.tabs.borrow_mut();
    if from >= tabs.len() { return; }
    let t = tabs.remove(from); let to = to.min(tabs.len());
    let sib = if to == 0 { None } else { Some(tabs[to - 1].rev.clone()) };
    u.tabs_box.reorder_child_after(&t.rev, sib.as_ref());
    tabs.insert(to, t);
}

// ---------------------------------------------------------------- состояние интерфейса
fn display_uri(s: &str) -> String {
    if s.starts_with("light://") { return s.trim_end_matches('/').to_string(); }
    s.to_string()
}

fn sync(u: &U) {
    let Some(v) = cur(u) else { return };
    let s = v.uri().map(|s| s.to_string()).unwrap_or_default();
    if !u.typing.get() { u.url.set_text(&display_uri(&s)); }
    u.back.set_sensitive(v.can_go_back()); u.fwd.set_sensitive(v.can_go_forward());
    u.reload.set_child(Some(&icon(if v.is_loading() { "lt-stop" } else { "lt-reload" }, 25)));
    let ic = if s.starts_with("https://") { if v.tls_info().map(|(_, e)| e.is_empty()).unwrap_or(true) { "lt-lock" } else { "lt-warn" } } else if s.starts_with("http://") { "lt-warn" } else { "lt-shield" };
    u.shield.set_icon_name(Some(ic));
    let marked = u.data.borrow().bookmarks.iter().any(|b| b.url == s);
    u.star.set_icon_name(Some(if marked { "lt-star-on" } else { "lt-star" }));
    let page = s.strip_prefix("light://").map(|r| r.split(['/', '?', '#']).next().unwrap_or("").to_string()).unwrap_or_default();
    for (k, b, im) in u.side.iter() {
        let on = *k == page;
        if on { b.add_css_class("on"); } else { b.remove_css_class("on"); }
        let base = match *k { "start" => "lt-home", "bookmarks" => "lt-bookmark", "history" => "lt-history", "downloads" => "lt-download", _ => "lt-gear" };
        im.set_icon_name(Some(&if on { format!("{base}-on") } else { base.to_string() }));
    }
    let title = v.title().map(|t| t.to_string()).filter(|t| !t.is_empty()).unwrap_or_else(|| "Новая вкладка".into());
    u.win.set_title(Some(&format!("{title} — Light")));
}

fn progress(u: &U, v: &WebView) {
    let p = v.estimated_load_progress();
    if v.is_loading() && p < 1.0 { u.prog.set_opacity(1.0); u.prog.set_fraction(p.max(0.08)); }
    else { u.prog.set_fraction(1.0); u.prog.set_opacity(0.0); }
}

fn on_title(u: &U, v: &WebView) {
    let t = v.title().map(|t| t.to_string()).filter(|t| !t.is_empty());
    if let Some(tab) = tab_of(u, v) {
        let txt = t.clone().unwrap_or_else(|| v.uri().map(|s| display_uri(&s)).unwrap_or_else(|| "Новая вкладка".into()));
        tab.label.set_text(&txt); tab.bx.set_tooltip_text(Some(&txt));
    }
    // уточняем заголовок в последней записи истории
    if let (Some(t), Some(s)) = (t, v.uri()) {
        let mut d = u.data.borrow_mut();
        if let Some(h) = d.history.first_mut() { if h.url == s.as_str() { h.title = t; drop(d); mark(u); } }
    }
    if is_cur(u, v) { sync(u); }
}

fn on_icon(u: &U, v: &WebView) {
    let Some(t) = tab_of(u, v) else { return };
    let s = v.uri().map(|s| s.to_string()).unwrap_or_default();
    if s.starts_with("light://") || s.is_empty() { t.icon.set_icon_name(Some("lt-logo")); return; }
    match v.favicon() { Some(tex) => t.icon.set_paintable(Some(&tex)), None => t.icon.set_icon_name(Some("lt-globe")) }
    t.icon.set_pixel_size(18);
}

fn set_fullscreen(u: &U, on: bool) {
    u.fullscreen.set(on);
    for c in u.chrome.iter() { c.set_visible(!on); }
    if on { u.win.fullscreen(); } else { u.win.unfullscreen(); }
}

fn toast(u: &U, text: &str) {
    u.toast_lbl.set_text(text); u.toast_rev.set_reveal_child(true);
    if let Some(s) = u.toast_src.borrow_mut().take() { s.remove(); }
    let w = Rc::downgrade(u);
    let id = glib::timeout_add_local_once(std::time::Duration::from_millis(1800), move || if let Some(u) = w.upgrade() { u.toast_src.borrow_mut().take(); u.toast_rev.set_reveal_child(false); });
    *u.toast_src.borrow_mut() = Some(id);
}

// ---------------------------------------------------------------- навигация
fn resolve(u: &U, text: &str) -> String {
    let t = text.trim();
    if t.is_empty() { return "light://start".into(); }
    let low = t.to_lowercase();
    for p in ["http://", "https://", "light:", "file:", "about:", "data:", "view-source:"] { if low.starts_with(p) { return t.to_string(); } }
    if t.starts_with('/') { return format!("file://{t}"); }
    let host = low.split(['/', '?', '#']).next().unwrap_or("");
    let looks = !t.contains(' ') && (host.contains('.') && !host.ends_with('.') || host.starts_with("localhost") || host.split(':').next().map(|h| h.parse::<std::net::Ipv4Addr>().is_ok()).unwrap_or(false));
    if looks { return if host.starts_with("localhost") || host.starts_with("127.") { format!("http://{t}") } else { format!("https://{t}") }; }
    let q = glib::Uri::escape_string(t, None, false);
    match u.data.borrow().cfg.engine.as_str() {
        "yandex" => format!("https://yandex.kz/search/?text={q}"),
        "duckduckgo" => format!("https://duckduckgo.com/?q={q}"),
        "bing" => format!("https://www.bing.com/search?q={q}"),
        _ => format!("https://www.google.com/search?q={q}"),
    }
}

fn policy(u: &U, v: &WebView, d: &webkit6::PolicyDecision, ty: webkit6::PolicyDecisionType) -> bool {
    use webkit6::{NavigationPolicyDecision, PolicyDecisionType as T, ResponsePolicyDecision};
    match ty {
        T::NavigationAction | T::NewWindowAction => {
            let Some(nd) = d.downcast_ref::<NavigationPolicyDecision>() else { return false };
            let Some(a) = nd.navigation_action() else { return false };
            let target = a.request().and_then(|r| r.uri()).map(|s| s.to_string()).unwrap_or_default();
            // внутренний API нельзя открыть как страницу
            if target.starts_with("light://") && target.contains("/api/") { d.ignore(); return true; }
            // средняя кнопка или Ctrl+клик по ссылке — в фоновой вкладке
            let mods = gdk::ModifierType::from_bits_truncate(a.modifiers());
            if a.navigation_type() == webkit6::NavigationType::LinkClicked && (a.mouse_button() == 2 || mods.contains(gdk::ModifierType::CONTROL_MASK)) {
                d.ignore(); new_tab(u, Some(&target), false, None); toast(u, "Открыто в новой вкладке"); return true;
            }
            false
        }
        T::Response => {
            let Some(rd) = d.downcast_ref::<ResponsePolicyDecision>() else { return false };
            if rd.is_main_frame_main_resource() && !rd.is_mime_type_supported() { d.download(); return true; }
            let _ = v; false
        }
        _ => false,
    }
}

fn find(u: &U, text: &str, dir: i32) {
    let Some(fc) = cur(u).and_then(|v| v.find_controller()) else { return };
    if text.is_empty() { fc.search_finish(); u.find_count.set_text(""); u.find_entry.remove_css_class("nf"); return; }
    match dir { 1 => fc.search_next(), -1 => fc.search_previous(), _ => {
        let o = webkit6::FindOptions::CASE_INSENSITIVE | webkit6::FindOptions::WRAP_AROUND;
        let (fe, cnt) = (u.find_entry.clone(), u.find_count.clone());
        let (fe2, cnt2) = (fe.clone(), cnt.clone());
        // одноразовые обработчики результата
        let h1 = Rc::new(RefCell::new(None)); let h2 = Rc::new(RefCell::new(None));
        let (h1a, h2a) = (h1.clone(), h2.clone());
        *h1.borrow_mut() = Some(fc.connect_counted_matches(move |f, n| { fe.remove_css_class("nf"); cnt.set_text(&format!("{n} совп.")); if let Some(h) = h1a.borrow_mut().take() { f.disconnect(h); } }));
        *h2.borrow_mut() = Some(fc.connect_failed_to_find_text(move |f| { fe2.add_css_class("nf"); cnt2.set_text("0 совп."); if let Some(h) = h2a.borrow_mut().take() { f.disconnect(h); } }));
        fc.count_matches(text, o.bits(), 999);
        fc.search(text, o.bits(), 999);
    } }
}
fn open_find(u: &U) { u.find_rev.set_reveal_child(true); u.find_entry.grab_focus(); u.find_entry.select_region(0, -1); }
fn close_find(u: &U) {
    if !u.find_rev.reveals_child() { return; }
    u.find_rev.set_reveal_child(false);
    if let Some(fc) = cur(u).and_then(|v| v.find_controller()) { fc.search_finish(); }
    if let Some(v) = cur(u) { v.grab_focus(); }
}

fn suggest(u: &U, q: &str) {
    let q = q.trim().to_lowercase();
    while let Some(r) = u.sugg_list.first_child() { u.sugg_list.remove(&r); }
    u.sugg_urls.borrow_mut().clear();
    if q.is_empty() { u.sugg.popdown(); return; }
    let mut items: Vec<(String, String)> = vec![];
    {
        let d = u.data.borrow();
        let mut seen = std::collections::HashSet::new();
        for (t, s) in d.bookmarks.iter().map(|b| (&b.title, &b.url)).chain(d.history.iter().map(|h| (&h.title, &h.url))) {
            if items.len() >= 6 { break; }
            if (s.to_lowercase().contains(&q) || t.to_lowercase().contains(&q)) && seen.insert(s.clone()) { items.push((t.clone(), s.clone())); }
        }
    }
    let typed = resolve(u, &q);
    let search_row = (format!("{}  —  {}", q, if typed.starts_with("https://www.google.com/search") || typed.contains("search") || typed.contains("?q=") || typed.contains("?text=") { "поиск" } else { "перейти" }), typed);
    items.insert(0, search_row);
    for (t, s) in items.iter() {
        let b = gtk::Box::new(gtk::Orientation::Vertical, 2);
        let lt = gtk::Label::new(Some(if t.is_empty() { s } else { t })); lt.add_css_class("t"); lt.set_xalign(0.0); lt.set_ellipsize(gtk::pango::EllipsizeMode::End);
        let lu = gtk::Label::new(Some(&display_uri(s))); lu.add_css_class("u"); lu.set_xalign(0.0); lu.set_ellipsize(gtk::pango::EllipsizeMode::End);
        b.append(&lt); b.append(&lu);
        u.sugg_list.append(&b);
        u.sugg_urls.borrow_mut().push(s.clone());
    }
    let pw = u.sugg.parent().map(|p| (p.width(), p.height())).unwrap_or((600, 40));
    u.sugg.set_size_request((pw.0 - 24).max(300), -1);
    u.sugg.set_pointing_to(Some(&gdk::Rectangle::new(0, 2, pw.0, pw.1)));
    if !u.sugg.is_visible() { u.sugg.popup(); }
}

fn site_info(u: &U) {
    let Some(v) = cur(u) else { return };
    let s = v.uri().map(|s| s.to_string()).unwrap_or_default();
    let msg = if s.starts_with("https://") { "Соединение защищено (HTTPS)" } else if s.starts_with("http://") { "Соединение не защищено — не вводите пароли" } else { "Встроенная страница Light" };
    toast(u, msg);
}

// ---------------------------------------------------------------- история и закладки
fn record_history(u: &U, v: &WebView) {
    if u.private { return; }
    let Some(s) = v.uri().map(|s| s.to_string()) else { return };
    if !(s.starts_with("http://") || s.starts_with("https://")) { return; }
    let title = v.title().map(|t| t.to_string()).unwrap_or_default();
    {
        let mut d = u.data.borrow_mut();
        if d.history.first().map(|h| h.url == s).unwrap_or(false) { d.history[0].t = now(); if !title.is_empty() { d.history[0].title = title; } }
        else { d.history.insert(0, Hist { title, url: s, t: now() }); d.history.truncate(MAX_HIST); }
    }
    mark(u);
}

fn toggle_bookmark(u: &U) {
    let Some(v) = cur(u) else { return };
    let Some(s) = v.uri().map(|s| s.to_string()) else { return };
    if s.starts_with("light://") { return; }
    let added = {
        let mut d = u.data.borrow_mut();
        if let Some(i) = d.bookmarks.iter().position(|b| b.url == s) { d.bookmarks.remove(i); false }
        else { d.bookmarks.insert(0, Link { title: v.title().map(|t| t.to_string()).unwrap_or_else(|| s.clone()), url: s }); true }
    };
    mark(u); sync(u);
    toast(u, if added { "Добавлено в закладки" } else { "Удалено из закладок" });
}

// ---------------------------------------------------------------- загрузки
fn download_dir() -> PathBuf {
    let d = glib::user_special_dir(glib::UserDirectory::Downloads).unwrap_or_else(|| glib::home_dir().join("Загрузки"));
    let _ = std::fs::create_dir_all(&d); d
}

fn download(u: &U, d: &webkit6::Download) {
    let src = d.request().and_then(|r| r.uri()).map(|s| s.to_string()).unwrap_or_default();
    let idx = Rc::new(Cell::new(usize::MAX));
    { let w = Rc::downgrade(u); let idx = idx.clone(); let src = src.clone();
      d.connect_decide_destination(move |d, name| {
        let Some(u) = w.upgrade() else { return false };
        let dir = download_dir(); let name = if name.is_empty() { "download" } else { name };
        let p = Path::new(name); let stem = p.file_stem().map(|s| s.to_string_lossy().to_string()).unwrap_or_else(|| name.into());
        let ext = p.extension().map(|e| format!(".{}", e.to_string_lossy())).unwrap_or_default();
        let mut path = dir.join(name); let mut i = 1;
        while path.exists() { path = dir.join(format!("{stem} ({i}){ext}")); i += 1; }
        d.set_destination(&path.to_string_lossy());
        let fname = path.file_name().map(|s| s.to_string_lossy().to_string()).unwrap_or_default();
        if !u.private { let mut data = u.data.borrow_mut(); data.downloads.insert(0, Dl { name: fname.clone(), path: path.to_string_lossy().into(), url: src.clone(), size: 0, t: now(), state: "run".into(), progress: 0.0 }); data.downloads.truncate(200); }
        idx.set(0);
        toast(&u, &format!("Загрузка: {fname}"));
        true
      }); }
    let find = |u: &U, d: &webkit6::Download| -> Option<usize> { let p = d.destination()?.to_string(); let p = p.strip_prefix("file://").unwrap_or(&p).to_string(); u.data.borrow().downloads.iter().position(|x| x.path == p) };
    { let w = Rc::downgrade(u); d.connect_received_data(move |d, _| if let Some(u) = w.upgrade() {
        if let Some(i) = find(&u, d) { let mut data = u.data.borrow_mut(); let x = &mut data.downloads[i];
            x.progress = d.estimated_progress(); if let Some(r) = d.response() { x.size = r.content_length(); } }
    }); }
    { let w = Rc::downgrade(u); d.connect_finished(move |d| if let Some(u) = w.upgrade() {
        let mut name = String::new();
        if let Some(i) = find(&u, d) { let mut data = u.data.borrow_mut(); let x = &mut data.downloads[i];
            if x.state == "run" { x.state = "done".into(); x.progress = 1.0; if let Ok(m) = std::fs::metadata(&x.path) { x.size = m.len(); } name = x.name.clone(); } }
        mark(&u);
        if !name.is_empty() { toast(&u, &format!("Загружено: {name}")); let _ = std::process::Command::new("notify-send").args(["-a", "Light", "Загрузка завершена", &name]).spawn(); }
    }); }
    { let w = Rc::downgrade(u); d.connect_failed(move |d, _| if let Some(u) = w.upgrade() {
        if let Some(i) = find(&u, d) { u.data.borrow_mut().downloads[i].state = "fail".into(); }
        mark(&u); toast(&u, "Загрузка не удалась");
    }); }
}

// ---------------------------------------------------------------- разрешения сайтов
fn permission(u: &U, v: &WebView, req: &webkit6::PermissionRequest) {
    let host = v.uri().and_then(|s| glib::Uri::parse(&s, glib::UriFlags::NONE).ok()).and_then(|x| x.host()).map(|h| h.to_string()).unwrap_or_else(|| "Сайт".into());
    let tn = req.type_().name().to_string();
    let what = if tn.contains("Geolocation") { "ваше местоположение" } else if tn.contains("Notification") { "показ уведомлений" }
        else if tn.contains("UserMedia") { "камеру или микрофон" } else if tn.contains("Clipboard") { "доступ к буферу обмена" }
        else if tn.contains("PointerLock") { "захват курсора" } else if tn.contains("DeviceInfo") { "список камер и микрофонов" } else { "дополнительное разрешение" };
    if tn.contains("Website") || tn.contains("DeviceInfo") { req.allow(); return; }
    let dlg = gtk::AlertDialog::builder().modal(true).message(format!("{host} запрашивает {what}")).detail("Разрешить этому сайту?").buttons(["Запретить", "Разрешить"]).cancel_button(0).default_button(1).build();
    let req = req.clone();
    dlg.choose(Some(&u.win), None::<&gio::Cancellable>, move |r| { if r == Ok(1) { req.allow(); } else { req.deny(); } });
}

// ---------------------------------------------------------------- блокировщик рекламы
fn apply_adblock(u: &U) {
    u.ucm.remove_all_filters();
    if !u.data.borrow().cfg.adblock { return; }
    let list = std::fs::read_to_string(u.assets.join("blocklist.txt")).unwrap_or_default();
    let hosts: Vec<&str> = list.lines().map(|l| l.trim()).filter(|l| !l.is_empty() && !l.starts_with('#')).collect();
    let rules: Vec<serde_json::Value> = hosts.iter().map(|h| serde_json::json!({
        "trigger": {"url-filter": format!("^[^:]+://+([^:/]+\\.)?{}[:/]", regex_escape(h)), "load-type": ["third-party"]}, "action": {"type": "block"}})).collect();
    let json = serde_json::to_string(&rules).unwrap_or_else(|_| "[]".into());
    let id = format!("ads-{}-{}", hosts.len(), json.len());
    let dir = glib::user_cache_dir().join("light/filters"); let _ = std::fs::create_dir_all(&dir);
    let store = webkit6::UserContentFilterStore::new(&dir.to_string_lossy());
    let ucm = u.ucm.clone(); let store2 = store.clone(); let id2 = id.clone();
    store.load(&id, None::<&gio::Cancellable>, move |r| match r {
        Ok(f) => ucm.add_filter(&f),
        Err(_) => { let ucm = ucm.clone(); store2.save(&id2, &glib::Bytes::from_owned(json.into_bytes()), None::<&gio::Cancellable>, move |r| match r {
            Ok(f) => ucm.add_filter(&f), Err(e) => eprintln!("light: блокировщик не собран: {e}") }); }
    });
}
fn regex_escape(s: &str) -> String { s.chars().map(|c| if c.is_ascii_alphanumeric() || c == '-' { c.to_string() } else { format!("\\{c}") }).collect() }

// ---------------------------------------------------------------- light:// и API
fn scheme(u: &U, req: &webkit6::URISchemeRequest) {
    let full = req.uri().map(|s| s.to_string()).unwrap_or_default();
    let rest = full.trim_start_matches("light://");
    let (hostpath, query) = rest.split_once('?').map(|(a, b)| (a, b)).unwrap_or((rest, ""));
    let hostpath = hostpath.split('#').next().unwrap_or("");
    let (host, path) = hostpath.split_once('/').unwrap_or((hostpath, ""));
    let reply = |bytes: Vec<u8>, mime: &str| {
        let len = bytes.len() as i64;
        let st = gio::MemoryInputStream::from_bytes(&glib::Bytes::from_owned(bytes));
        req.finish(&st, len, Some(mime));
    };
    if let Some(cmd) = path.strip_prefix("api/") {
        // API доступен только самим страницам light:// (не обычным сайтам)
        let from_light = req.web_view().and_then(|v| v.uri()).map(|s| s.starts_with("light://")).unwrap_or(false);
        if !from_light { let mut e = glib::Error::new(gio::IOErrorEnum::PermissionDenied, "forbidden"); req.finish_error(&mut e); return; }
        let arg = query.split('&').find_map(|kv| kv.strip_prefix("d=")).map(|v| glib::Uri::unescape_string(&v.replace('+', " "), None::<&str>).map(|s| s.to_string()).unwrap_or_default()).unwrap_or_default();
        let out = api(u, cmd, &arg, req.web_view());
        reply(out.into_bytes(), "application/json");
        return;
    }
    if host == "start" && path.starts_with("ico/") {
        match icon_for(path.trim_start_matches("ico/")) {
            Some((b, mime)) => reply(b, mime),
            None => { let mut e = glib::Error::new(gio::IOErrorEnum::NotFound, "нет значка"); req.finish_error(&mut e); }
        }
        return;
    }
    let file = if path.is_empty() { if host == "start" { "start.html".to_string() } else { "page.html".to_string() } } else { path.rsplit('/').next().unwrap_or("").to_string() };
    let ok = !file.is_empty() && !file.contains("..") && ["start", "bookmarks", "history", "downloads", "settings"].contains(&host);
    let p = u.assets.join(&file);
    match (ok, std::fs::read(&p)) {
        (true, Ok(b)) => {
            let mime = match p.extension().and_then(|e| e.to_str()).unwrap_or("") { "html" => "text/html", "svg" => "image/svg+xml", "jpg" | "jpeg" => "image/jpeg", "png" => "image/png", "css" => "text/css", "js" => "text/javascript", _ => "application/octet-stream" };
            reply(b, mime)
        }
        _ => { let mut e = glib::Error::new(gio::IOErrorEnum::NotFound, "Страница не найдена"); req.finish_error(&mut e); }
    }
}

// ---------------------------------------------------------------- значки сайтов (кэш на диске)
// Значок берём с самого сайта или из публичных сервисов и храним в ~/.cache/light/icons: дальше стартовая страница работает без сети.
fn icon_dir() -> PathBuf { glib::user_cache_dir().join("light/icons") }
fn host_ok(h: &str) -> bool { !h.is_empty() && h.len() < 100 && h.chars().all(|c| c.is_ascii_alphanumeric() || c == '.' || c == '-') && !h.starts_with('.') && !h.contains("..") }
fn sniff(b: &[u8]) -> Option<&'static str> {
    if b.starts_with(b"\x89PNG") { Some("image/png") } else if b.starts_with(&[0xff, 0xd8]) { Some("image/jpeg") } else if b.starts_with(b"GIF8") { Some("image/gif") }
    else if b.starts_with(&[0, 0, 1, 0]) { Some("image/x-icon") } else if b.len() > 12 && &b[0..4] == b"RIFF" && &b[8..12] == b"WEBP" { Some("image/webp") }
    else { let h = String::from_utf8_lossy(&b[..b.len().min(300)]).to_lowercase(); if h.contains("<svg") { Some("image/svg+xml") } else { None } }
}
fn icon_for(host: &str) -> Option<(Vec<u8>, &'static str)> {
    let host = host.split('?').next().unwrap_or("").to_lowercase();
    if !host_ok(&host) { return None; }
    // официальные значки, лежащие в комплекте (brands/<сайт>.svg): работают без сети, пробуем сайт и его родительские домены
    {
        let a = assets_dir().join("brands"); let mut h = host.as_str();
        loop {
            if let Ok(b) = std::fs::read(a.join(format!("{h}.svg"))) { return Some((b, "image/svg+xml")); }
            match h.split_once('.') { Some((_, rest)) if rest.contains('.') => h = rest, _ => break }
        }
    }
    let dir = icon_dir(); let p = dir.join(format!("{host}.img"));
    let age = |p: &Path| std::fs::metadata(p).and_then(|m| m.modified()).ok().and_then(|t| t.elapsed().ok()).map(|d| d.as_secs());
    let have = std::fs::read(&p).ok().and_then(|b| sniff(&b).map(|m| (b, m)));
    let stale = match age(&p) { Some(a) => a > 30 * 86400, None => true };
    let failed_recently = age(&dir.join(format!("{host}.none"))).map(|a| a < 600).unwrap_or(false);
    if (have.is_none() || stale) && !failed_recently { fetch_icon_bg(host); }
    have
}
fn fetch_icon_bg(host: String) {
    use std::sync::{Mutex, OnceLock};
    static BUSY: OnceLock<Mutex<std::collections::HashSet<String>>> = OnceLock::new();
    let busy = BUSY.get_or_init(|| Mutex::new(Default::default()));
    if !busy.lock().map(|mut s| s.insert(host.clone())).unwrap_or(false) { return; }
    std::thread::spawn(move || {
        let dir = icon_dir(); let _ = std::fs::create_dir_all(&dir);
        let tmpl: Vec<String> = match std::env::var("LIGHT_ICON_SOURCES") {
            Ok(v) => v.split(';').map(String::from).collect(),
            Err(_) => ["https://{host}/apple-touch-icon.png", "https://www.google.com/s2/favicons?domain={host}&sz=128", "https://icons.duckduckgo.com/ip3/{host}.ico", "https://{host}/favicon.ico"].iter().map(|s| s.to_string()).collect(),
        };
        let tmp = dir.join(format!("{host}.part")); let mut ok = false;
        for t in tmpl {
            let url = t.replace("{host}", &host);
            let r = std::process::Command::new("curl").args(["-fsSL", "--max-time", "7", "--connect-timeout", "4", "--max-filesize", "600000", "-A", "Mozilla/5.0 (X11; Linux x86_64) Light", "-o"]).arg(&tmp).arg(&url).status();
            if r.map(|s| s.success()).unwrap_or(false) {
                if let Ok(b) = std::fs::read(&tmp) { if b.len() > 80 && sniff(&b).is_some() && std::fs::rename(&tmp, dir.join(format!("{host}.img"))).is_ok() { ok = true; break; } }
            }
        }
        let _ = std::fs::remove_file(&tmp);
        if ok { let _ = std::fs::remove_file(dir.join(format!("{host}.none"))); } else { let _ = std::fs::write(dir.join(format!("{host}.none")), b""); }
        if let Some(b) = BUSY.get() { if let Ok(mut s) = b.lock() { s.remove(&host); } }
    });
}

fn api(u: &U, cmd: &str, arg: &str, view: Option<WebView>) -> String {
    let ok = r#"{"ok":true}"#.to_string();
    match cmd {
        "state" => {
            let d = u.data.borrow();
            serde_json::json!({"cfg": d.cfg, "tiles": d.tiles, "bookmarks": d.bookmarks, "history": d.history.iter().take(1500).collect::<Vec<_>>(),
                "downloads": d.downloads, "private": u.private, "version": VERSION,
                "webkit": format!("{}.{}.{}", webkit6::functions::major_version(), webkit6::functions::minor_version(), webkit6::functions::micro_version())}).to_string()
        }
        "cfg" => {
            if let Ok(serde_json::Value::Object(patch)) = serde_json::from_str::<serde_json::Value>(arg) {
                let before = u.data.borrow().cfg.adblock;
                { let mut d = u.data.borrow_mut();
                  let mut cur = serde_json::to_value(&d.cfg).unwrap_or_default();
                  if let serde_json::Value::Object(m) = &mut cur { for (k, v) in patch { m.insert(k, v); } }
                  if let Ok(c) = serde_json::from_value(cur) { d.cfg = c; } }
                mark(u);
                if before != u.data.borrow().cfg.adblock { apply_adblock(u); }
            }
            ok
        }
        "tiles" => { if let Ok(t) = serde_json::from_str::<Vec<Link>>(arg) { u.data.borrow_mut().tiles = t; mark(u); } ok }
        "go" => { let t = resolve(u, arg); if let Some(v) = view { let v2 = v.clone(); glib::idle_add_local_once(move || { v2.load_uri(&t); v2.grab_focus(); }); } ok }
        "newtab" => { let u2 = u.clone(); let a = arg.to_string(); glib::idle_add_local_once(move || { new_tab(&u2, Some(&a), false, None); toast(&u2, "Открыто в новой вкладке"); }); ok }
        "bm-del" => { u.data.borrow_mut().bookmarks.retain(|b| b.url != arg); mark(u); sync(u); ok }
        "hist-del" => { u.data.borrow_mut().history.retain(|h| h.url != arg); mark(u); ok }
        "hist-clear" => { u.data.borrow_mut().history.clear(); mark(u); ok }
        "dl-clear" => { u.data.borrow_mut().downloads.retain(|d| d.state == "run"); mark(u); ok }
        "dl-open" | "dl-folder" => {
            let known = u.data.borrow().downloads.iter().any(|d| d.path == arg);
            if known {
                let p = if cmd == "dl-folder" { Path::new(arg).parent().map(|p| p.to_string_lossy().to_string()).unwrap_or_default() } else { arg.to_string() };
                let prog = if glib::find_program_in_path("ssabitov-open").is_some() { "ssabitov-open" } else { "xdg-open" };
                let _ = std::process::Command::new(prog).arg(p).spawn();
            }
            ok
        }
        "data-clear" => {
            if let Some(m) = u.session.website_data_manager() { m.clear(webkit6::WebsiteDataTypes::ALL, glib::TimeSpan::from_seconds(0), None::<&gio::Cancellable>, |_| {}); }
            ok
        }
        _ => r#"{"ok":false}"#.into(),
    }
}

fn error_page(u: &U, uri: &str, msg: &str) -> String {
    let _ = u;
    let esc = |s: &str| s.replace('&', "&amp;").replace('<', "&lt;").replace('>', "&gt;");
    let host = glib::Uri::parse(uri, glib::UriFlags::NONE).ok().and_then(|x| x.host()).map(|h| h.to_string()).unwrap_or_else(|| uri.to_string());
    format!(r##"<!DOCTYPE html><html lang="ru"><head><meta charset="utf-8"><title>{h}</title><style>
html,body{{margin:0;height:100%;background:#06122b;color:#eef3fb;font-family:Inter,"Noto Sans",sans-serif;display:flex;align-items:center;justify-content:center}}
.c{{max-width:520px;padding:30px;animation:in .5s cubic-bezier(.16,.84,.24,1) both}}@keyframes in{{from{{opacity:0;transform:translateY(14px)}}}}
.i{{width:64px;height:64px;border-radius:18px;background:rgba(76,141,255,.15);display:flex;align-items:center;justify-content:center;margin-bottom:22px}}
h1{{font-size:26px;font-weight:600;margin:0 0 10px}}p{{color:#9fb0cc;font-size:15px;line-height:1.5;margin:0 0 24px;word-break:break-word}}
button{{height:40px;padding:0 20px;border-radius:11px;border:0;background:#3b74e8;color:#fff;font:500 15px Inter,sans-serif;cursor:pointer;transition:background .15s,transform .1s}}
button:hover{{background:#4c8dff}}button:active{{transform:scale(.96)}}</style></head><body><div class="c">
<div class="i"><svg width="34" height="34" viewBox="0 0 24 24" fill="none" stroke="#8fb8ff" stroke-width="1.7" stroke-linecap="round"><circle cx="12" cy="12" r="8.3"/><path d="M3.7 12h16.6M12 3.7c2.3 2.3 3.4 5.1 3.4 8.3s-1.1 6-3.4 8.3c-2.3-2.3-3.4-5.1-3.4-8.3S9.7 6 12 3.7z"/></svg></div>
<h1>Не удаётся открыть сайт</h1><p><b>{h}</b><br>{m}</p><button onclick="location.reload()">Повторить</button></div></body></html>"##, h = esc(&host), m = esc(msg))
}

// ---------------------------------------------------------------- сохранение
fn mark(u: &U) {
    if u.private || u.dirty.replace(true) { return; }
    let w = Rc::downgrade(u);
    glib::timeout_add_local_once(std::time::Duration::from_millis(1500), move || if let Some(u) = w.upgrade() { save_now(&u); });
}
fn save_now(u: &U) {
    if u.private { return; }
    u.dirty.set(false);
    let tmp = u.store.join("state.json.tmp");
    if let Ok(b) = serde_json::to_vec(&*u.data.borrow()) { if std::fs::write(&tmp, b).is_ok() { let _ = std::fs::rename(&tmp, u.store.join("state.json")); } }
}
fn save_session(u: &U) {
    if u.private { return; }
    let s: Vec<String> = u.tabs.borrow().iter().filter_map(|t| t.view.uri().map(|s| s.to_string())).filter(|s| !s.starts_with("light://start")).collect();
    u.data.borrow_mut().session = s;
}

// ---------------------------------------------------------------- меню и действия
fn menus(u: &U, ext: &gtk::MenuButton, av: &gtk::MenuButton, menu: &gtk::MenuButton) {
    let m = gio::Menu::new();
    let a = gio::Menu::new(); a.append(Some("Новая вкладка"), Some("win.newtab")); a.append(Some("Новое приватное окно"), Some("win.private")); a.append(Some("Открыть закрытую вкладку"), Some("win.reopen"));
    let b = gio::Menu::new(); b.append(Some("Закладки"), Some("win.bookmarks")); b.append(Some("История"), Some("win.history")); b.append(Some("Загрузки"), Some("win.downloads"));
    let c = gio::Menu::new(); c.append(Some("Найти на странице"), Some("win.find")); c.append(Some("Увеличить"), Some("win.zin")); c.append(Some("Уменьшить"), Some("win.zout")); c.append(Some("Сбросить масштаб"), Some("win.zreset"));
    c.append(Some("Печать…"), Some("win.print")); c.append(Some("Инструменты разработчика"), Some("win.devtools"));
    let d = gio::Menu::new(); d.append(Some("Настройки"), Some("win.settings")); d.append(Some("Выход"), Some("win.quit"));
    for s in [&a, &b, &c, &d] { m.append_section(None, s); }
    let pm = gtk::PopoverMenu::from_model(Some(&m)); pm.add_css_class("menu"); pm.set_has_arrow(false); menu.set_popover(Some(&pm));

    // «пазл»: защита
    let pane = gtk::Box::new(gtk::Orientation::Vertical, 10); pane.set_margin_top(8); pane.set_margin_bottom(8); pane.set_margin_start(10); pane.set_margin_end(10); pane.set_width_request(300);
    let h = gtk::Label::new(Some("Защита")); h.add_css_class("h"); h.set_xalign(0.0); pane.append(&h);
    let row = gtk::Box::new(gtk::Orientation::Horizontal, 12);
    let l = gtk::Label::new(Some("Блокировщик рекламы и трекеров")); l.set_hexpand(true); l.set_xalign(0.0); l.set_wrap(true);
    let sw = gtk::Switch::new(); sw.set_active(u.data.borrow().cfg.adblock); sw.set_valign(gtk::Align::Center);
    row.append(&l); row.append(&sw); pane.append(&row);
    let d1 = gtk::Label::new(Some("Встроен в движок: списки фильтров компилируются один раз и почти не тратят память. Расширения из магазина Chrome не поддерживаются.")); d1.add_css_class("d"); d1.set_wrap(true); d1.set_xalign(0.0); d1.set_max_width_chars(36); pane.append(&d1);
    { let w = Rc::downgrade(u); sw.connect_active_notify(move |s| if let Some(u) = w.upgrade() { u.data.borrow_mut().cfg.adblock = s.is_active(); mark(&u); apply_adblock(&u); toast(&u, if s.is_active() { "Блокировщик включён — обновите страницу" } else { "Блокировщик выключен" }); }); }
    let p = gtk::Popover::new(); p.add_css_class("pane"); p.set_has_arrow(false); p.set_child(Some(&pane)); ext.set_popover(Some(&p));

    // профиль
    let pane2 = gtk::Box::new(gtk::Orientation::Vertical, 8); pane2.set_margin_top(8); pane2.set_margin_bottom(8); pane2.set_margin_start(10); pane2.set_margin_end(10); pane2.set_width_request(260);
    let h2 = gtk::Label::new(Some(if u.private { "Приватное окно" } else { "Профиль Ssabitov" })); h2.add_css_class("h"); h2.set_xalign(0.0); pane2.append(&h2);
    let d2 = gtk::Label::new(Some(if u.private { "История, cookie и данные форм не сохраняются после закрытия окна." } else { "Данные хранятся только на этом компьютере." })); d2.add_css_class("d"); d2.set_wrap(true); d2.set_xalign(0.0); d2.set_max_width_chars(32); pane2.append(&d2);
    let bp = gtk::Button::with_label("Новое приватное окно"); bp.set_action_name(Some("win.private")); pane2.append(&bp);
    let bs = gtk::Button::with_label("Настройки"); bs.set_action_name(Some("win.settings")); pane2.append(&bs);
    let p2 = gtk::Popover::new(); p2.add_css_class("pane"); p2.set_has_arrow(false); p2.set_child(Some(&pane2)); av.set_popover(Some(&p2));
    for pp in [&p, &p2] { let pp2 = pp.clone(); bp.connect_clicked(move |_| pp2.popdown()); let pp3 = pp.clone(); bs.connect_clicked(move |_| pp3.popdown()); }
}

fn actions(u: &U) {
    let add = |name: &str, f: Box<dyn Fn(&U)>| { let a = gio::SimpleAction::new(name, None); let w = Rc::downgrade(u); a.connect_activate(move |_, _| if let Some(u) = w.upgrade() { f(&u) }); u.win.add_action(&a); };
    add("newtab", Box::new(|u| { new_tab(u, None, true, None); }));
    add("private", Box::new(|_| { let exe = std::env::current_exe().unwrap_or_else(|_| "ssabitov-light".into()); let _ = std::process::Command::new(exe).arg("--private").spawn(); }));
    add("reopen", Box::new(|u| { let s = u.closed.borrow_mut().pop(); if let Some(s) = s { new_tab(u, Some(&s), true, None); } }));
    for p in ["bookmarks", "history", "downloads", "settings"] { add(p, Box::new(move |u| { if let Some(v) = cur(u) { v.load_uri(&format!("light://{p}")); } })); }
    add("find", Box::new(|u| open_find(u)));
    add("zin", Box::new(|u| zoom(u, 0.1))); add("zout", Box::new(|u| zoom(u, -0.1))); add("zreset", Box::new(|u| zoom(u, 0.0)));
    add("print", Box::new(|u| { if let Some(v) = cur(u) { webkit6::PrintOperation::new(&v).run_dialog(Some(&u.win)); } }));
    add("devtools", Box::new(|u| { if let Some(i) = cur(u).and_then(|v| v.inspector()) { i.show(); } }));
    add("quit", Box::new(|u| { u.win.close(); }));
}

fn zoom(u: &U, d: f64) {
    let Some(v) = cur(u) else { return };
    let z = if d == 0.0 { 1.0 } else { ((v.zoom_level() + d) * 10.0).round() / 10.0 };
    let z = z.clamp(0.3, 3.0); v.set_zoom_level(z);
    toast(u, &format!("Масштаб {}%", (z * 100.0).round()));
}

fn shortcuts(u: &U) {
    // перехватываем до страницы — сочетания браузера работают всегда
    let kc = gtk::EventControllerKey::new(); kc.set_propagation_phase(gtk::PropagationPhase::Capture);
    let w = Rc::downgrade(u);
    kc.connect_key_pressed(move |_, key, _, st| {
        let Some(u) = w.upgrade() else { return glib::Propagation::Proceed };
        let ctrl = st.contains(gdk::ModifierType::CONTROL_MASK); let shift = st.contains(gdk::ModifierType::SHIFT_MASK); let alt = st.contains(gdk::ModifierType::ALT_MASK);
        let k = key.to_lower();
        let act = |n: &str| { let _ = gtk::prelude::WidgetExt::activate_action(&u.win, &format!("win.{n}"), None); };
        let stop = glib::Propagation::Stop;
        if ctrl && !alt {
            match k {
                gdk::Key::t if shift => { act("reopen"); return stop }
                gdk::Key::t => { act("newtab"); return stop }
                gdk::Key::n if shift => { act("private"); return stop }
                gdk::Key::w | gdk::Key::F4 => { if let Some(v) = cur(&u) { close_tab(&u, &v); } return stop }
                gdk::Key::l => { u.url.grab_focus(); u.url.select_region(0, -1); return stop }
                gdk::Key::r => { if let Some(v) = cur(&u) { if shift { v.reload_bypass_cache(); } else { v.reload(); } } return stop }
                gdk::Key::f => { act("find"); return stop }
                gdk::Key::d => { toggle_bookmark(&u); return stop }
                gdk::Key::h => { act("history"); return stop }
                gdk::Key::j => { act("downloads"); return stop }
                gdk::Key::o if shift => { act("bookmarks"); return stop }
                gdk::Key::p => { act("print"); return stop }
                gdk::Key::i if shift => { act("devtools"); return stop }
                gdk::Key::plus | gdk::Key::equal | gdk::Key::KP_Add => { act("zin"); return stop }
                gdk::Key::minus | gdk::Key::KP_Subtract => { act("zout"); return stop }
                gdk::Key::_0 | gdk::Key::KP_0 => { act("zreset"); return stop }
                gdk::Key::Tab | gdk::Key::ISO_Left_Tab | gdk::Key::Page_Down | gdk::Key::Page_Up => {
                    let back = shift || k == gdk::Key::ISO_Left_Tab || k == gdk::Key::Page_Up;
                    let n = u.tabs.borrow().len(); if n == 0 { return stop }
                    let i = cur(&u).and_then(|v| index_of(&u, &v)).unwrap_or(0);
                    let j = if back { (i + n - 1) % n } else { (i + 1) % n };
                    let v = u.tabs.borrow()[j].view.clone(); select(&u, &v); return stop
                }
                _ => {}
            }
            // Ctrl+1…8 — вкладка по номеру, Ctrl+9 — последняя
            let digits = [gdk::Key::_1, gdk::Key::_2, gdk::Key::_3, gdk::Key::_4, gdk::Key::_5, gdk::Key::_6, gdk::Key::_7, gdk::Key::_8, gdk::Key::_9];
            if let Some(d) = digits.iter().position(|x| *x == k) {
                let n = u.tabs.borrow().len(); if n == 0 { return stop }
                let j = if d == 8 { n - 1 } else { d.min(n - 1) };
                let v = u.tabs.borrow()[j].view.clone(); select(&u, &v); return stop
            }
        }
        if alt && !ctrl {
            match k { gdk::Key::Left => { if let Some(v) = cur(&u) { v.go_back(); } return stop }
                      gdk::Key::Right => { if let Some(v) = cur(&u) { v.go_forward(); } return stop }
                      gdk::Key::Home => { if let Some(v) = cur(&u) { v.load_uri("light://start"); } return stop }
                      _ => {} }
        }
        match k {
            gdk::Key::F5 => { if let Some(v) = cur(&u) { v.reload(); } stop }
            gdk::Key::F6 => { u.url.grab_focus(); u.url.select_region(0, -1); stop }
            gdk::Key::F11 => { let f = !u.fullscreen.get(); set_fullscreen(&u, f); stop }
            gdk::Key::F12 => { act("devtools"); stop }
            gdk::Key::Escape if u.fullscreen.get() && !u.url.has_focus() => { if let Some(v) = cur(&u) { if v.is_loading() { v.stop_loading(); } } glib::Propagation::Proceed }
            _ => glib::Propagation::Proceed,
        }
    });
    u.win.add_controller(kc);
    // жест мыши «назад/вперёд» (боковые кнопки)
    let g = gtk::GestureClick::new(); g.set_button(0); g.set_propagation_phase(gtk::PropagationPhase::Capture);
    let w = Rc::downgrade(u);
    g.connect_pressed(move |g, _, _, _| if let Some(u) = w.upgrade() { match g.current_button() { 8 => { if let Some(v) = cur(&u) { v.go_back(); } } 9 => { if let Some(v) = cur(&u) { v.go_forward(); } } _ => {} } });
    u.win.add_controller(g);
}
