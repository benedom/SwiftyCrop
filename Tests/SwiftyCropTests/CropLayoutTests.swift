import XCTest
@testable import SwiftyCrop

/// Tests for laying out the image and the mask in the crop area, and for keeping the selection
/// when the crop area changes size (device rotation, window resizing, folding or unfolding a foldable).
final class CropLayoutTests: XCTestCase {
  func testImageIsFittedIntoTheCropAreaWithACenteredMask() {
    let viewModel = Self.makeViewModel()
    let imageSize = CGSize(width: 3000, height: 4000)
    viewModel.updateLayout(containerSize: CGSize(width: 390, height: 600), imageSize: imageSize)

    XCTAssertEqual(viewModel.imageSizeInView.width, 390, accuracy: 0.001)
    XCTAssertEqual(viewModel.imageSizeInView.height, 520, accuracy: 0.001)
    XCTAssertEqual(viewModel.maskSize, CGSize(width: 260, height: 260))
    XCTAssertEqual(viewModel.scale, 1)
    XCTAssertEqual(viewModel.offset, .zero)

    // 260 of the 390 points the image is wide are 2000 of its 3000 points, centred.
    Self.assertEqual(viewModel.calculateCropRect(imageSize: imageSize), CGRect(x: 500, y: 1000, width: 2000, height: 2000))
  }

  func testVeryWideImageIsScaledUpToCoverAFullSizeMask() {
    let viewModel = Self.makeViewModel()
    let imageSize = CGSize(width: 4000, height: 1000)
    viewModel.updateLayout(containerSize: CGSize(width: 390, height: 600), imageSize: imageSize)

    // The image is displayed only 97.5 points high, but the mask is not shrunk to that height…
    XCTAssertEqual(viewModel.imageSizeInView.height, 97.5, accuracy: 0.001)
    XCTAssertEqual(viewModel.maskSize, CGSize(width: 260, height: 260))
    // …the image starts out scaled up just enough to cover it, and can still be magnified from there.
    let (minScale, maxScale) = viewModel.calculateMagnificationGestureMaxValues()
    XCTAssertEqual(minScale, 260 / 97.5, accuracy: 0.001)
    XCTAssertEqual(maxScale, minScale * 4, accuracy: 0.001)
    XCTAssertEqual(viewModel.scale, minScale, accuracy: 0.001)

    Self.assertEqual(viewModel.calculateCropRect(imageSize: imageSize), CGRect(x: 1500, y: 0, width: 1000, height: 1000))
  }

  func testVeryTallImageIsScaledUpToCoverAFullSizeMask() {
    let viewModel = Self.makeViewModel()
    let imageSize = CGSize(width: 600, height: 6000)
    viewModel.updateLayout(containerSize: CGSize(width: 390, height: 600), imageSize: imageSize)

    XCTAssertEqual(viewModel.maskSize, CGSize(width: 260, height: 260))
    Self.assertEqual(viewModel.calculateCropRect(imageSize: imageSize), CGRect(x: 0, y: 2700, width: 600, height: 600))
  }

  func testMaskFitsIntoASmallCropArea() {
    let viewModel = Self.makeViewModel()
    viewModel.updateLayout(containerSize: CGSize(width: 560, height: 230), imageSize: CGSize(width: 1000, height: 1000))

    XCTAssertEqual(viewModel.maskSize, CGSize(width: 230, height: 230))
  }

  func testResizingTheCropAreaKeepsTheSameRegionInsideTheMask() {
    let viewModel = Self.makeViewModel()
    let imageSize = CGSize(width: 3000, height: 4000)
    viewModel.updateLayout(containerSize: CGSize(width: 390, height: 600), imageSize: imageSize)

    // Zoom in and drag the image towards a corner.
    viewModel.scale = 2
    viewModel.offset = CGSize(width: 80, height: -120)
    viewModel.lastScale = viewModel.scale
    viewModel.lastOffset = viewModel.offset
    let selection = viewModel.calculateCropRect(imageSize: imageSize)

    // Rotate to landscape: less height, so the image and the mask get smaller.
    viewModel.updateLayout(containerSize: CGSize(width: 800, height: 220), imageSize: imageSize)
    XCTAssertEqual(viewModel.maskSize, CGSize(width: 220, height: 220))
    Self.assertEqual(viewModel.calculateCropRect(imageSize: imageSize), selection)
    Self.assertOffsetIsWithinLimits(viewModel)
    XCTAssertEqual(viewModel.lastScale, viewModel.scale)
    XCTAssertEqual(viewModel.lastOffset, viewModel.offset)

    // And back.
    viewModel.updateLayout(containerSize: CGSize(width: 390, height: 600), imageSize: imageSize)
    XCTAssertEqual(viewModel.maskSize, CGSize(width: 260, height: 260))
    Self.assertEqual(viewModel.calculateCropRect(imageSize: imageSize), selection)
    Self.assertOffsetIsWithinLimits(viewModel)
  }

  func testResizingTheCropAreaKeepsTheMaskOnTheImageWhenTheScaleIsLimited() {
    let viewModel = Self.makeViewModel()
    let imageSize = CGSize(width: 3000, height: 4000)
    viewModel.updateLayout(containerSize: CGSize(width: 390, height: 600), imageSize: imageSize)

    // Zoom in all the way and drag the image as far right as it goes, so the mask shows its left edge.
    viewModel.scale = 4
    viewModel.offset = CGSize(width: viewModel.calculateDragGestureMax().x, height: 0)
    XCTAssertEqual(viewModel.calculateCropRect(imageSize: imageSize).minX, 0, accuracy: 0.5)

    // In a short, wide crop area the image is displayed much smaller, so keeping the same region
    // would need more than the maximum magnification. The region grows, but has to stay on the image.
    viewModel.updateLayout(containerSize: CGSize(width: 1000, height: 300), imageSize: imageSize)
    XCTAssertEqual(viewModel.scale, viewModel.calculateMagnificationGestureMaxValues().1, accuracy: 0.001)
    Self.assertOffsetIsWithinLimits(viewModel)
    let cropRect = viewModel.calculateCropRect(imageSize: imageSize)
    XCTAssertEqual(cropRect.minX, 0, accuracy: 0.5)
    XCTAssertLessThanOrEqual(cropRect.maxY, imageSize.height + 0.5)
  }

  func testSameOrEmptySizeKeepsTheCurrentSelection() {
    let viewModel = Self.makeViewModel()
    let imageSize = CGSize(width: 3000, height: 4000)
    let containerSize = CGSize(width: 390, height: 600)
    viewModel.updateLayout(containerSize: containerSize, imageSize: imageSize)
    viewModel.scale = 2
    viewModel.offset = CGSize(width: 50, height: 50)

    viewModel.updateLayout(containerSize: containerSize, imageSize: imageSize)
    viewModel.updateLayout(containerSize: .zero, imageSize: imageSize)

    XCTAssertEqual(viewModel.scale, 2)
    XCTAssertEqual(viewModel.offset, CGSize(width: 50, height: 50))
    XCTAssertEqual(viewModel.containerSize, containerSize)
  }

  func testANewImageInTheSameCropAreaIsLaidOutAgain() {
    let viewModel = Self.makeViewModel()
    let containerSize = CGSize(width: 390, height: 600)
    viewModel.updateLayout(containerSize: containerSize, imageSize: CGSize(width: 3000, height: 4000))
    viewModel.scale = 2
    viewModel.offset = CGSize(width: 50, height: 50)

    // The host swaps in a very wide image while the crop area keeps its size.
    let newImageSize = CGSize(width: 4000, height: 1000)
    viewModel.updateLayout(containerSize: containerSize, imageSize: newImageSize)

    XCTAssertEqual(viewModel.imageSizeInView.width, 390, accuracy: 0.001)
    XCTAssertEqual(viewModel.imageSizeInView.height, 97.5, accuracy: 0.001)
    // The new image starts out centered, scaled up just enough to cover the mask.
    XCTAssertEqual(viewModel.scale, viewModel.calculateMagnificationGestureMaxValues().0, accuracy: 0.001)
    XCTAssertEqual(viewModel.offset, .zero)
    XCTAssertEqual(viewModel.lastScale, viewModel.scale)
    XCTAssertEqual(viewModel.lastOffset, viewModel.offset)
    Self.assertEqual(viewModel.calculateCropRect(imageSize: newImageSize), CGRect(x: 1500, y: 0, width: 1000, height: 1000))
  }

  func testRectangleMaskKeepsItsResizedAspectRatioWhenTheCropAreaChanges() {
    let viewModel = Self.makeViewModel(maskShape: .rectangle, rectAspectRatio: 4 / 3)
    let imageSize = CGSize(width: 1200, height: 900)
    viewModel.updateLayout(containerSize: CGSize(width: 390, height: 600), imageSize: imageSize)
    XCTAssertEqual(viewModel.maskSize.width / viewModel.maskSize.height, 4 / 3, accuracy: 0.001)

    viewModel.resizeMaskByHeightDelta(60)
    let resizedAspectRatio = viewModel.maskSize.width / viewModel.maskSize.height

    viewModel.updateLayout(containerSize: CGSize(width: 800, height: 300), imageSize: imageSize)
    XCTAssertEqual(viewModel.maskSize.width / viewModel.maskSize.height, resizedAspectRatio, accuracy: 0.001)
    XCTAssertLessThanOrEqual(viewModel.maskSize.height, 300)
  }

  func testRectangleMaskCanBeResizedBeyondTheDisplayedImage() {
    let viewModel = Self.makeViewModel(maskShape: .rectangle, rectAspectRatio: 4 / 3)
    let imageSize = CGSize(width: 4000, height: 1000)
    viewModel.updateLayout(containerSize: CGSize(width: 390, height: 600), imageSize: imageSize)

    // The image is displayed 97.5 points high; the mask may still grow up to the height of the crop area.
    viewModel.resizeMaskByHeightDelta(1000)
    XCTAssertEqual(viewModel.maskSize.height, 600, accuracy: 0.001)

    // The image is scaled up so that it still covers the mask.
    XCTAssertGreaterThanOrEqual(viewModel.imageSizeInView.height * viewModel.scale, viewModel.maskSize.height - 0.001)
  }

  // MARK: - Helpers

  private static func makeViewModel(maskShape: MaskShape = .circle, rectAspectRatio: CGFloat = 1) -> CropViewModel {
    CropViewModel(
      maskRadius: 130,
      maxMagnificationScale: 4,
      maskShape: maskShape,
      rectAspectRatio: rectAspectRatio,
      minAspectRatio: 0.1,
      maxAspectRatio: 10
    )
  }

  private static func assertEqual(
    _ rect: CGRect,
    _ expected: CGRect,
    accuracy: CGFloat = 0.5,
    file: StaticString = #filePath,
    line: UInt = #line
  ) {
    XCTAssertEqual(rect.minX, expected.minX, accuracy: accuracy, "minX", file: file, line: line)
    XCTAssertEqual(rect.minY, expected.minY, accuracy: accuracy, "minY", file: file, line: line)
    XCTAssertEqual(rect.width, expected.width, accuracy: accuracy, "width", file: file, line: line)
    XCTAssertEqual(rect.height, expected.height, accuracy: accuracy, "height", file: file, line: line)
  }

  private static func assertOffsetIsWithinLimits(
    _ viewModel: CropViewModel,
    file: StaticString = #filePath,
    line: UInt = #line
  ) {
    let maxOffset = viewModel.calculateDragGestureMax()
    XCTAssertLessThanOrEqual(abs(viewModel.offset.width), maxOffset.x + 0.001, file: file, line: line)
    XCTAssertLessThanOrEqual(abs(viewModel.offset.height), maxOffset.y + 0.001, file: file, line: line)
  }
}
