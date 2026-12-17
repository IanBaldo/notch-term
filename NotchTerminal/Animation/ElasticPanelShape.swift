import SwiftUI

struct ElasticPanelShape: InsettableShape {
    var progress: CGFloat
    var hasNotch: Bool
    var topInset: CGFloat
    var notchWidth: CGFloat
    var edgePadding: CGFloat
    var insetAmount: CGFloat = 0

    init(
        progress: CGFloat,
        hasNotch: Bool = true,
        topInset: CGFloat = 34,
        notchWidth: CGFloat = 190,
        edgePadding: CGFloat = 0,
        insetAmount: CGFloat = 0
    ) {
        self.progress = progress
        self.hasNotch = hasNotch
        self.topInset = topInset
        self.notchWidth = notchWidth
        self.edgePadding = edgePadding
        self.insetAmount = insetAmount
    }

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func inset(by amount: CGFloat) -> Self {
        var copy = self
        copy.insetAmount += amount
        return copy
    }

    func path(in rect: CGRect) -> Path {
        let topBorderInset = hasNotch ? 0 : insetAmount
        let settledRect = CGRect(
            x: rect.minX + edgePadding + insetAmount,
            y: rect.minY + topBorderInset,
            width: max(1, rect.width - ((edgePadding + insetAmount) * 2)),
            height: max(1, rect.height - edgePadding - insetAmount - topBorderInset)
        )

        let p = max(0, progress)
        if p <= 0.0001 {
            return collapsedPath(in: settledRect)
        }

        let unitP = min(p, 1)
        let overshoot = min(max(0, p - 1), 0.12)

        // Phase 1 leads downward from the center while horizontal expansion lags behind.
        let centerDropBase = unitP < 0.66
            ? 1 - pow(1 - (unitP / 0.66), 2.25)
            : 1
        let centerT = centerDropBase + (overshoot * 0.90)
        let sideT = smoothstep(edge0: 0.10, edge1: 0.86, x: unitP) + (overshoot * 0.72)

        let widthT = smoothstep(edge0: 0.14, edge1: 0.90, x: unitP) + (overshoot * 0.68)
        let topWidthT = smoothstep(edge0: 0.22, edge1: 0.94, x: unitP) + (overshoot * 0.42)

        let anchorWidth = min(
            settledRect.width,
            hasNotch ? max(120, notchWidth) : 160
        )
        let anchorBottomY = settledRect.minY + 4

        let topHalfW = lerp(anchorWidth * 0.5, settledRect.width * 0.5, topWidthT)
        let bottomHalfW = lerp(anchorWidth * 0.5, settledRect.width * 0.5, widthT)

        let topY = settledRect.minY
        let sideBottomY = lerp(anchorBottomY, settledRect.maxY, sideT)
        let centerBottomY = lerp(anchorBottomY, settledRect.maxY, centerT)
        let sag = max(0, centerBottomY - sideBottomY)

        let topRadius: CGFloat = hasNotch ? 0 : lerp(3, 14, min(1, widthT))
        let verticalSpan = max(2, sideBottomY - topY)
        let rawBottomRadius = lerp(min(12, anchorBottomY - topY), 16, min(1, widthT))
        let bottomRadius = min(rawBottomRadius, bottomHalfW * 0.85, verticalSpan * 0.45)

        let midX = settledRect.midX
        let topLeftX = midX - topHalfW
        let topRightX = midX + topHalfW
        let bottomLeftX = midX - bottomHalfW
        let bottomRightX = midX + bottomHalfW

        let wallTopY = topY + topRadius
        let wallBottomY = sideBottomY - bottomRadius

        var path = Path()
        path.move(to: CGPoint(x: topLeftX + topRadius, y: topY))
        path.addLine(to: CGPoint(x: topRightX - topRadius, y: topY))

        if topRadius > 0 {
            path.addArc(
                center: CGPoint(x: topRightX - topRadius, y: wallTopY),
                radius: topRadius,
                startAngle: .degrees(-90),
                endAngle: .degrees(0),
                clockwise: false
            )
        }

        // Right elastic side wall connecting top shoulder to bottom corner.
        path.addCurve(
            to: CGPoint(x: bottomRightX, y: wallBottomY),
            control1: CGPoint(x: topRightX, y: lerp(wallTopY, wallBottomY, 0.42)),
            control2: CGPoint(x: bottomRightX, y: lerp(wallTopY, wallBottomY, 0.58))
        )

        if bottomRadius > 0 {
            path.addArc(
                center: CGPoint(x: bottomRightX - bottomRadius, y: wallBottomY),
                radius: bottomRadius,
                startAngle: .degrees(0),
                endAngle: .degrees(90),
                clockwise: false
            )
        }

        // Bottom edge with center-first downward elastic sag (4/3 sag places t=0.5 exactly at centerBottomY).
        let bottomSpan = max(0, (bottomRightX - bottomRadius) - (bottomLeftX + bottomRadius))
        let controlY = sideBottomY + (sag * (4.0 / 3.0))
        path.addCurve(
            to: CGPoint(x: bottomLeftX + bottomRadius, y: sideBottomY),
            control1: CGPoint(x: (bottomRightX - bottomRadius) - (bottomSpan * 0.35), y: controlY),
            control2: CGPoint(x: (bottomLeftX + bottomRadius) + (bottomSpan * 0.35), y: controlY)
        )

        if bottomRadius > 0 {
            path.addArc(
                center: CGPoint(x: bottomLeftX + bottomRadius, y: wallBottomY),
                radius: bottomRadius,
                startAngle: .degrees(90),
                endAngle: .degrees(180),
                clockwise: false
            )
        }

        // Left elastic side wall mirroring the right edge.
        path.addCurve(
            to: CGPoint(x: topLeftX, y: wallTopY),
            control1: CGPoint(x: bottomLeftX, y: lerp(wallTopY, wallBottomY, 0.58)),
            control2: CGPoint(x: topLeftX, y: lerp(wallTopY, wallBottomY, 0.42))
        )

        if topRadius > 0 {
            path.addArc(
                center: CGPoint(x: topLeftX + topRadius, y: wallTopY),
                radius: topRadius,
                startAngle: .degrees(180),
                endAngle: .degrees(270),
                clockwise: false
            )
        }

        path.closeSubpath()
        return path
    }

    private func collapsedPath(in settledRect: CGRect) -> Path {
        let anchorWidth = min(
            settledRect.width,
            hasNotch ? max(120, notchWidth) : 160
        )
        let anchorHeight: CGFloat = 4
        let collapsedRect = CGRect(
            x: settledRect.midX - (anchorWidth * 0.5),
            y: settledRect.minY,
            width: anchorWidth,
            height: anchorHeight
        )
        return Path(roundedRect: collapsedRect, cornerRadius: 2)
    }

    private func lerp(_ a: CGFloat, _ b: CGFloat, _ t: CGFloat) -> CGFloat {
        a + ((b - a) * t)
    }

    private func smoothstep(edge0: CGFloat, edge1: CGFloat, x: CGFloat) -> CGFloat {
        guard edge1 > edge0 else { return x >= edge1 ? 1 : 0 }
        let t = min(max((x - edge0) / (edge1 - edge0), 0), 1)
        return t * t * (3 - (2 * t))
    }
}
