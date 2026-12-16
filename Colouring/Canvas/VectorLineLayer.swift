import UIKit

/// The line art drawn from a one-page PDF. It is tiled, so only the visible part is drawn, at the
/// resolution of the current zoom: the lines stay sharp however far the child zooms in.
final class VectorLineLayer: CATiledLayer {
    private var page: CGPDFPage?

    init?(url: URL) {
        guard let page = CGPDFDocument(url as CFURL)?.page(at: 1) else { return nil }
        self.page = page
        super.init()
        levelsOfDetail = 4
        levelsOfDetailBias = 3 // up to 8 times the sheet's own size
        tileSize = CGSize(width: 512, height: 512)
    }

    override init(layer: Any) {
        page = (layer as? VectorLineLayer)?.page
        super.init(layer: layer)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override class func fadeDuration() -> CFTimeInterval { 0 }

    /// Called on background threads, one tile at a time.
    override func draw(in ctx: CGContext) {
        guard let page else { return }
        let box = page.getBoxRect(.mediaBox)
        ctx.saveGState()
        // PDF counts y from the bottom, the layer from the top.
        ctx.translateBy(x: 0, y: bounds.height)
        ctx.scaleBy(x: bounds.width / box.width, y: -bounds.height / box.height)
        ctx.translateBy(x: -box.minX, y: -box.minY)
        ctx.drawPDFPage(page)
        ctx.restoreGState()
    }
}
