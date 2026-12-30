
import Foundation
public struct VoiceInfo: Identifiable, Equatable {
    public let id:String; public let name:String; public let language:String
    public let female:Bool; public let file:String; public let summary:String
    public var languages:[String]{ language.hasPrefix("en") ? ["en-US","en-NZ","en-AU","en-GB","en"] : [language] }
}
public enum TextChunker {
    public static func chunks(_ text:String, maxLength:Int=180) -> [String] {
        let t=text.trimmingCharacters(in:.whitespacesAndNewlines); if t.isEmpty{return []}
        var out:[String]=[]; var cur=""
        for sentence in t.split(separator:".", omittingEmptySubsequences:false) {
            let s=String(sentence).trimmingCharacters(in:.whitespaces)
            if s.isEmpty{continue}
            let piece=s+"."
            if piece.count>maxLength {
                if !cur.isEmpty{out.append(cur);cur=""}
                var rest=piece
                while rest.count>maxLength {
                    let idx=rest.index(rest.startIndex, offsetBy:maxLength)
                    let cut=rest[..<idx].lastIndex(of:" ") ?? idx
                    out.append(String(rest[..<cut]).trimmingCharacters(in:.whitespaces))
                    rest=String(rest[cut...]).trimmingCharacters(in:.whitespaces)
                }
                if !rest.isEmpty{cur=rest}
            } else if cur.count+piece.count+1>maxLength { out.append(cur); cur=piece }
            else { cur=cur.isEmpty ? piece : cur+" "+piece }
        }
        if !cur.isEmpty{out.append(cur)}
        return out
    }
}
public enum AudioFix {
    /// Rate by resampling (pitch moves with rate, like classic voices), volume, clamp.
    public static func apply(_ samples:[Float], rate:Double, volume:Double) -> [Float] {
        var s=samples
        let r=max(0.4,min(2.5,rate))
        if abs(r-1)>0.01 && s.count>2 {
            let n=max(1,Int(Double(s.count)/r)); var o=[Float](repeating:0,count:n)
            for i in 0..<n { let pos=Double(i)*r; let j=min(s.count-2,Int(pos)); let f=Float(pos-Double(j))
                o[i]=s[j]*(1-f)+s[j+1]*f }
            s=o
        }
        let v=Float(max(0,min(1,volume)))
        return s.map{max(-1,min(1,$0*v))}
    }
    public static func silence(ms:Int, sampleRate:Double=24000)->[Float]{[Float](repeating:0,count:max(0,Int(sampleRate*Double(ms)/1000)))}
}
public struct ModelFile: Identifiable, Equatable {
    public let name:String; public let url:String; public let approxBytes:Int64; public let required:Bool
    /// Smallest believable size. Small JSON (config.json ~209 bytes) is legitimate,
    /// so no blanket 1 KB floor: default is a quarter of expected, minimum 50 bytes.
    public let minBytes:Int64
    public init(name:String,url:String,approxBytes:Int64,required:Bool,minBytes:Int64?=nil){
        self.name=name; self.url=url; self.approxBytes=approxBytes; self.required=required
        self.minBytes=minBytes ?? max(50,approxBytes/4)
    }
    public var id:String{name}
    public func isValid(size:Int64)->Bool{ size>=minBytes }
}
public enum ModelStore {
    public static var directory: URL {
        if let g=AppGroup.current { return g.url.appendingPathComponent("Models",isDirectory:true) }
        let docs=FileManager.default.urls(for:.documentDirectory,in:.userDomainMask).first!
        return docs.appendingPathComponent("Models",isDirectory:true)
    }
    public static func ensureDirectory(){ try? FileManager.default.createDirectory(at:directory,withIntermediateDirectories:true) }
    public static func url(_ name:String)->URL{ directory.appendingPathComponent(name) }
    public static func present(_ name:String)->Bool{
        var isDir:ObjCBool=false
        guard FileManager.default.fileExists(atPath:url(name).path,isDirectory:&isDir), !isDir.boolValue else{return false}
        let size=(try? FileManager.default.attributesOfItem(atPath:url(name).path)[.size] as? NSNumber)?.int64Value ?? 0
        return size>1024
    }
    public static func present(_ f:ModelFile)->Bool{
        var isDir:ObjCBool=false
        guard FileManager.default.fileExists(atPath:url(f.name).path,isDirectory:&isDir), !isDir.boolValue else{return false}
        return f.isValid(size:size(f.name))
    }
    public static func size(_ name:String)->Int64{ (try? FileManager.default.attributesOfItem(atPath:url(name).path)[.size] as? NSNumber)?.int64Value ?? 0 }
    public static func diagnostics(files:[ModelFile])->String{
        var lines=["App: NeuTTS Voice 0.1.1 build 2",
          "Shared container: "+(AppGroup.current.map{$0.id+" at "+$0.url.path} ?? "NONE - VoiceOver extension cannot see downloaded model. Install with iLoader (preserves App Groups), not Sideloadly/LiveContainer."),
          "Model folder: "+directory.path]
        for f in files { lines.append("\(f.name): \(present(f) ? "\(size(f.name)) bytes" : "missing")") }
        lines.append("Extension last report: "+(UserDefaults(suiteName:AppGroup.current?.id)?.string(forKey:"extensionReport") ?? "none yet - open Settings, Accessibility, VoiceOver, Speech, Voices once, or restart device if list is stale"))
        return lines.joined(separator:"\n")
    }
}
