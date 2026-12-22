import QtQuick 2.0;
import calamares.slideshow 1.0;

Presentation {
    id: presentation
    Timer { interval: 6000; running: true; repeat: true; onTriggered: presentation.goToNextSlide() }
    Slide {
        Rectangle { anchors.fill: parent; color: "#14614e" }
        Text { anchors.centerIn: parent; color: "white"; font.pixelSize: 26; horizontalAlignment: Text.AlignHCenter
               text: "Bem-vindo ao Menta OS\nLeve como o Xfce, inspirado no Linux Mint e no iOS." }
    }
    Slide {
        Rectangle { anchors.fill: parent; color: "#1a7fd6" }
        Text { anchors.centerIn: parent; color: "white"; font.pixelSize: 26; horizontalAlignment: Text.AlignHCenter
               text: "Tudo que você precisa já vem pronto:\nnavegador, arquivos, terminal, calculadora e editor de texto." }
    }
    Slide {
        Rectangle { anchors.fill: parent; color: "#d9435a" }
        Text { anchors.centerIn: parent; color: "white"; font.pixelSize: 26; horizontalAlignment: Text.AlignHCenter
               text: "Instale mais programas pelo Synaptic\nou no terminal com sudo apt install." }
    }
}
