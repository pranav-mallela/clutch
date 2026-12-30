// Finds people or text in pictures, with the Mac's own Vision. Nothing leaves the Mac.
// players.js builds and runs this. It reads requests from stdin, each a letter (P for people,
// T for text), a 4-byte big-endian length and a JPEG, and answers each with a line of JSON:
// P: [[left, top, right, bottom, joints, feet], ...]   T: [[text, left, top, right, bottom], ...]
// in fractions of the picture, measured from the top left.
import Foundation
import ImageIO
import Vision

setvbuf(stdout, nil, _IOLBF, 0)
let input = FileHandle.standardInput

func read(_ count: Int) -> Data? {
  var data = Data()
  while data.count < count {
    let part = input.readData(ofLength: count - data.count)
    if part.isEmpty { return nil }   // Clutch has gone
    data.append(part)
  }
  return data
}

struct Joint { let x, y: Double; let foot: Bool }

// Vision sometimes joins parts of two people into one body. No real body has a gap between
// joints of a third of its height, so split it there.
func split(_ joints: [Joint]) -> [[Joint]] {
  let sorted = joints.sorted { $0.y < $1.y }
  guard sorted.count > 1, let first = sorted.first, let last = sorted.last else { return joints.isEmpty ? [] : [joints] }
  let gaps = zip(sorted, sorted.dropFirst()).map { $1.y - $0.y }
  let widest = gaps.indices.max { gaps[$0] < gaps[$1] }!
  if gaps[widest] < 0.05 || gaps[widest] < 0.3 * (last.y - first.y) { return [sorted] }
  return split(Array(sorted[...widest])) + split(Array(sorted[(widest + 1)...]))
}

func text(in image: CGImage) -> [[Any]] {
  let request = VNRecognizeTextRequest()
  request.recognitionLevel = .accurate
  request.usesLanguageCorrection = false
  try? VNImageRequestHandler(cgImage: image).perform([request])
  return (request.results ?? []).compactMap { line in
    guard let words = line.topCandidates(1).first?.string else { return nil }
    let box = line.boundingBox
    return [words] + [box.minX, 1 - box.maxY, box.maxX, 1 - box.minY].map { ($0 * 10000).rounded() / 10000 }
  }
}

func people(in image: CGImage) -> [[Double]] {
  let request = VNDetectHumanBodyPoseRequest()
  try? VNImageRequestHandler(cgImage: image).perform([request])
  return (request.results ?? []).flatMap { body -> [[Double]] in
    let joints = ((try? body.recognizedPoints(.all)) ?? [:]).filter { $0.value.confidence > 0.2 }
      .map { Joint(x: $0.value.x, y: 1 - $0.value.y, foot: $0.key == .leftAnkle || $0.key == .rightAnkle) }
    return split(joints).map { part in
      let x = part.map(\.x), y = part.map(\.y)
      return [x.min()!, y.min()!, x.max()!, y.max()!, Double(part.count), Double(part.filter(\.foot).count)]
        .map { ($0 * 10000).rounded() / 10000 }
    }
  }
}

while let kind = read(1), let head = read(4) {
  let length = head.reduce(0) { $0 << 8 | Int($1) }
  guard length > 0, length < 20_000_000, let jpeg = read(length) else { break }
  let found: [Any] = autoreleasepool {
    guard let source = CGImageSourceCreateWithData(jpeg as CFData, nil),
          let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return [] }
    return kind == Data("T".utf8) ? text(in: image) : people(in: image)
  }
  print(String(data: try! JSONSerialization.data(withJSONObject: found), encoding: .utf8)!)
}
