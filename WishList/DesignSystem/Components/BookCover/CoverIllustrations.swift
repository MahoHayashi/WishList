import SwiftUI

// 表紙の飾りに使う絵。座標と色はデザイン（docs/screens/WishList.html）の図形と同じ。

/// 5枚の花びらの花。
struct FlowerIllustration: View {
    let petal: Color
    let center: Color
    let size: CGFloat

    var body: some View {
        Canvas { context, canvasSize in
            // 40×40の座標で描く。
            context.scaleBy(x: canvasSize.width / 40, y: canvasSize.height / 40)
            for index in 0..<5 {
                var petalContext = context
                petalContext.translateBy(x: 20, y: 20)
                petalContext.rotate(by: .degrees(Double(index) * 72))
                petalContext.fill(Path(ellipseIn: CGRect(x: -6, y: -17.5, width: 12, height: 16)), with: .color(petal))
            }
            context.fill(.circle(x: 20, y: 20, radius: 4.6), with: .color(center))
        }
        .frame(width: size, height: size)
    }
}

/// 紅葉の山の写真。
struct AutumnIllustration: View {
    var body: some View {
        PhotoCanvas { context in
            context.fill(Path(CGRect(x: 0, y: 0, width: 60, height: 60)), with: .color(Color(.Palette.Illustration.autumnSky)))
            context.fill(.circle(x: 44, y: 15, radius: 7), with: .color(Color(.Palette.Illustration.autumnSun)))
            context.fill(
                Path { path in
                    path.addLines([
                        CGPoint(x: 0, y: 40), CGPoint(x: 16, y: 24), CGPoint(x: 30, y: 38),
                        CGPoint(x: 42, y: 28), CGPoint(x: 60, y: 42), CGPoint(x: 60, y: 60), CGPoint(x: 0, y: 60),
                    ])
                },
                with: .color(Color(.Palette.Illustration.autumnMountain))
            )
            context.fill(
                Path { path in
                    path.move(to: CGPoint(x: 0, y: 47))
                    path.addCurve(to: CGPoint(x: 60, y: 48), control1: CGPoint(x: 14, y: 40), control2: CGPoint(x: 30, y: 42))
                    path.addLine(to: CGPoint(x: 60, y: 60))
                    path.addLine(to: CGPoint(x: 0, y: 60))
                },
                with: .color(Color(.Palette.Illustration.autumnGround))
            )
            context.fill(.circle(x: 12, y: 45, radius: 7), with: .color(Color(.Palette.Illustration.autumnRed)))
            context.fill(.circle(x: 24, y: 50, radius: 8), with: .color(Color(.Palette.Illustration.autumnOrange)))
            context.fill(.circle(x: 50, y: 50, radius: 9), with: .color(Color(.Palette.Illustration.autumnCrimson)))
        }
    }
}

/// 海の写真。
struct SeaIllustration: View {
    var body: some View {
        PhotoCanvas { context in
            context.fill(Path(CGRect(x: 0, y: 0, width: 60, height: 60)), with: .color(Color(.Palette.Illustration.seaSky)))
            context.fill(.circle(x: 42, y: 17, radius: 8), with: .color(Color(.Palette.Illustration.seaSun)))
            context.fill(Path(CGRect(x: 0, y: 32, width: 60, height: 28)), with: .color(Color(.Palette.Illustration.seaFar)))
            context.fill(
                Path { path in
                    path.move(to: CGPoint(x: 0, y: 40))
                    for x in stride(from: 0.0, to: 60, by: 20) {
                        path.addCurve(
                            to: CGPoint(x: x + 20, y: 40),
                            control1: CGPoint(x: x + 8, y: 37),
                            control2: CGPoint(x: x + 12, y: 43)
                        )
                    }
                    path.addLine(to: CGPoint(x: 60, y: 60))
                    path.addLine(to: CGPoint(x: 0, y: 60))
                },
                with: .color(Color(.Palette.Illustration.seaNear))
            )
            context.fill(
                Path { path in
                    path.move(to: CGPoint(x: 0, y: 52))
                    path.addCurve(to: CGPoint(x: 60, y: 54), control1: CGPoint(x: 14, y: 48), control2: CGPoint(x: 32, y: 48))
                    path.addLine(to: CGPoint(x: 60, y: 60))
                    path.addLine(to: CGPoint(x: 0, y: 60))
                },
                with: .color(Color(.Palette.Illustration.seaSand))
            )
        }
    }
}

/// 4枚の旗のガーランド。
struct GarlandIllustration: View {
    private static let flags: [(points: [CGPoint], color: Color)] = [
        ([CGPoint(x: 12, y: 25), CGPoint(x: 28, y: 29), CGPoint(x: 17, y: 43)], Color(.Palette.Illustration.petalBlush)),
        ([CGPoint(x: 34, y: 30), CGPoint(x: 50, y: 32), CGPoint(x: 41, y: 47)], Color(.Palette.Illustration.petalCream)),
        ([CGPoint(x: 56, y: 32), CGPoint(x: 72, y: 31), CGPoint(x: 65, y: 47)], Color(.Palette.Illustration.flagMint)),
        ([CGPoint(x: 78, y: 31), CGPoint(x: 94, y: 28), CGPoint(x: 89, y: 44)], Color(.Palette.Illustration.petalPink)),
    ]

    var body: some View {
        Canvas { context, _ in
            let string = Path { path in
                path.move(to: CGPoint(x: 4, y: 22))
                path.addCurve(to: CGPoint(x: 106, y: 26), control1: CGPoint(x: 30, y: 34), control2: CGPoint(x: 64, y: 36))
            }
            context.stroke(string, with: .color(Color(.Palette.Illustration.paper)), lineWidth: 1.5)
            for flag in Self.flags {
                context.fill(Path { $0.addLines(flag.points) }, with: .color(flag.color))
            }
        }
        .frame(width: 112, height: 70)
    }
}

/// 60×60の座標で描いた絵を、枠いっぱいに広げて表示する。はみ出す分は切り取る。
private struct PhotoCanvas: View {
    let draw: (GraphicsContext) -> Void

    var body: some View {
        Canvas { context, size in
            let scale = max(size.width, size.height) / 60
            context.translateBy(x: (size.width - 60 * scale) / 2, y: (size.height - 60 * scale) / 2)
            context.scaleBy(x: scale, y: scale)
            draw(context)
        }
        .clipped()
    }
}

private extension Path {
    static func circle(x: CGFloat, y: CGFloat, radius: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2))
    }
}
