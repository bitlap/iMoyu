import AppKit
import ImageIO
let img=NSImage(contentsOfFile:"brand.png")!.cgImage(forProposedRect:nil,context:nil,hints:nil)!
for dir in ["AppIcon.appiconset","LaunchImage.imageset"] {
let root=URL(fileURLWithPath:"ios/Runner/Assets.xcassets/"+dir)
let list=try JSONSerialization.jsonObject(with:Data(contentsOf:root.appendingPathComponent("Contents.json"))) as! [String:Any]
for row in list["images"] as! [[String:String]] {
let n=Int(Double((row["size"] ?? "112").components(separatedBy:"x")[0])! * Double(row["scale"]!.prefix(1))!)
let ctx=CGContext(data:nil,width:n,height:n,bitsPerComponent:8,bytesPerRow:0,space:CGColorSpace(name:CGColorSpace.sRGB)!,bitmapInfo:CGImageAlphaInfo.noneSkipLast.rawValue)!
ctx.interpolationQuality = .high
ctx.draw(img,in:CGRect(x:0,y:0,width:n,height:n))
let dest=CGImageDestinationCreateWithURL(root.appendingPathComponent(row["filename"]!) as CFURL,"public.png" as CFString,1,nil)!
CGImageDestinationAddImage(dest,ctx.makeImage()!,nil);precondition(CGImageDestinationFinalize(dest))
}}
