import QtQuick

// Keeps a widget's number from shifting as it changes length: pads the number its label starts with to `digits`
// places with figure spaces (U+2007), which are as wide as a digit in tabular figures, the bar's font setting. So 9%
// takes the room of 10%, and the icons after it stay put. Give it the widget; it finds the label by its objectName,
// "label", as YASB names it in Memory, Cpu and Gpu
Item {
    id: padding

    required property Item widget
    property int digits: 2

    visible: false

    function pad(text: string): string {
        return text.replace(/^\d+/, number => " ".repeat(Math.max(0, padding.digits - number.length)) + number)
    }

    function findLabel(item: Item): Item {
        for (const child of item.children) {
            if (child.objectName === "label")
                return child
            const found = findLabel(child)
            if (found)
                return found
        }
        return null
    }

    Component.onCompleted: {
        const label = findLabel(widget)
        if (label)
            label.text = Qt.binding(() => padding.pad(padding.widget.text))
        else
            console.warn("FigurePadding: no label in " + widget)
    }
}
