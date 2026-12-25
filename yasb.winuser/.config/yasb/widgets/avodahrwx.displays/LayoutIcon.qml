import QtQuick
import QtQuick.Shapes

// The bar's drawing of a layout, in Fluent's thin outline style: drawn in a 24-unit box and scaled to size. "extend"
// is two monitors, one behind and up-right of the other; "clone" two side by side showing the same picture; "single"
// one monitor; "other" one monitor with a question mark
Item {
    id: icon

    property string shape: "other"
    property color color
    property real size: 16

    readonly property var outlines: ({
        extend: "M7 7.5V5.5A1 1 0 0 1 8 4.5H20A1 1 0 0 1 21 5.5V13.5A1 1 0 0 1 20 14.5H18"
            + "M4 8H16A1 1 0 0 1 17 9V16.5A1 1 0 0 1 16 17.5H4A1 1 0 0 1 3 16.5V9A1 1 0 0 1 4 8Z"
            + "M10 17.5V20M7 20H13",
        clone: "M2.5 6H10A1 1 0 0 1 11 7V12.5A1 1 0 0 1 10 13.5H2.5A1 1 0 0 1 1.5 12.5V7A1 1 0 0 1 2.5 6Z"
            + "M14 6H21.5A1 1 0 0 1 22.5 7V12.5A1 1 0 0 1 21.5 13.5H14A1 1 0 0 1 13 12.5V7A1 1 0 0 1 14 6Z"
            + "M6.25 13.5V16.5M4.5 16.5H8M17.75 13.5V16.5M16 16.5H19.5",
        single: "M4 4.5H20A1 1 0 0 1 21 5.5V15.5A1 1 0 0 1 20 16.5H4A1 1 0 0 1 3 15.5V5.5A1 1 0 0 1 4 4.5Z"
            + "M12 16.5V19.5M8.5 19.5H15.5",
        other: "M4 4.5H20A1 1 0 0 1 21 5.5V15.5A1 1 0 0 1 20 16.5H4A1 1 0 0 1 3 15.5V5.5A1 1 0 0 1 4 4.5Z"
            + "M12 16.5V19.5M8.5 19.5H15.5"
            + "M10.25 8.5A1.75 1.75 0 1 1 12.75 10.1C12.25 10.35 12 10.7 12 11.25V11.5",
    })
    readonly property var fills: ({
        extend: "",
        clone: "M3.75 8.25H8.75V11.25H3.75Z M15.25 8.25H20.25V11.25H15.25Z",
        single: "",
        other: "M11.45 13.6A0.55 0.55 0 1 0 12.55 13.6A0.55 0.55 0 1 0 11.45 13.6Z",
    })

    implicitWidth: size
    implicitHeight: size

    Shape {
        width: 24
        height: 24
        scale: icon.size / 24
        transformOrigin: Item.TopLeft
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeColor: icon.color
            strokeWidth: 1.5
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin

            PathSvg {
                path: icon.outlines[icon.shape] ?? icon.outlines.other
            }
        }

        ShapePath {
            strokeColor: "transparent"
            strokeWidth: 0
            fillColor: icon.color

            PathSvg {
                path: icon.fills[icon.shape] ?? ""
            }
        }
    }
}
