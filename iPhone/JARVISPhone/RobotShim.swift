import SceneKit
import UIKit

// What the robottino's files (Sources/JARVIS/HUD/Robot), written for the Mac, need on iOS: the names of
// colours and fonts. Nothing here changes the Mac app.
typealias NSColor = UIColor
typealias NSFont = UIFont

extension UIColor {
    convenience init(srgbRed r: CGFloat, green g: CGFloat, blue b: CGFloat, alpha a: CGFloat) {
        self.init(red: r, green: g, blue: b, alpha: a)
    }
}
