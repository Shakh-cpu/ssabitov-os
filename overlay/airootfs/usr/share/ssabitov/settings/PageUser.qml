import QtQuick

Page {
    id: pg
    title: "Пользователь и пароль"
    subtitle: "Имя на экране входа, пароль и сведения об учётной записи"
    property string groups: ""
    Component.onCompleted: Sys.q("id -nG", out => pg.groups = (out[0] || "").split(" ").join(", "))
    Item {
        width: parent.width; height: 120
        Row {
            anchors.verticalCenter: parent.verticalCenter; spacing: 18
            Rectangle {
                width: 88; height: 88; radius: 44
                gradient: Gradient { GradientStop { position: 0; color: "#ff7a59" } GradientStop { position: 1; color: "#5b4bff" } }
                Text { anchors.centerIn: parent; text: (Sys.realName || "S").charAt(0).toUpperCase(); color: "white"; font.family: Theme.font; font.pixelSize: 38; font.weight: Font.Bold }
            }
            Column {
                anchors.verticalCenter: parent.verticalCenter; spacing: 4
                Text { text: Sys.realName || Sys.user; color: Theme.fg; font.family: Theme.font; font.pixelSize: 22; font.weight: Font.Bold }
                Text { text: "Логин: " + Sys.user + (Sys.isLive ? " · live-режим" : ""); color: Theme.dim; font.family: Theme.font; font.pixelSize: 13 }
                Text { text: pg.groups.indexOf("wheel") !== -1 ? "Администратор" : "Обычный пользователь"; color: Theme.faint; font.family: Theme.font; font.pixelSize: 12 }
            }
        }
    }
    Group {
        title: "Имя"
        footer: "Отображается на экране входа, экране блокировки и в меню."
        SRow {
            first: true; icon: "user"; iconBg: "#8e8e93"; title: "Отображаемое имя"
            Field { id: nameF; width: 220; text: Sys.realName; placeholder: "Ваше имя" }
            Btn { text: "Сохранить"; primary: true; disabled: nameF.text.trim() === "" || nameF.text === Sys.realName; onClicked: Sys.root(["realname", nameF.text.trim()], (o, c) => { if (c === 0) { Sys.toast("Имя изменено"); Sys.refreshIdentity() } }) }
        }
    }
    Group {
        title: "Безопасность входа"
        SRow {
            first: true; icon: "lock"; iconBg: "#30d158"; title: "Сменить пароль"; sub: "Откроется окно, где нужно ввести текущий и новый пароль"
            Btn { text: "Сменить…"; onClicked: Sys.terminal("echo '  Смена пароля пользователя " + Sys.user + "'; echo; passwd") }
        }
        SRow { title: "Пароль при пробуждении и после блокировки"; sub: "Всегда требуется — это защищает ваши данные"; Text { text: "Всегда"; color: Theme.dim; font.family: Theme.font; font.pixelSize: 12 } }
    }
    Group {
        title: "Сведения"
        SRow { first: true; title: "Группы"; Text { text: pg.groups; color: Theme.dim; font.family: Theme.font; font.pixelSize: 11; width: 300; elide: Text.ElideRight; horizontalAlignment: Text.AlignRight } }
        SRow { title: "Домашняя папка"; Text { text: Sys.home; color: Theme.dim; font.family: Theme.font; font.pixelSize: 12 } Btn { text: "Открыть"; onClicked: Sys.run(["thunar", Sys.home]) } }
    }
}
