
import Foundation
public enum AppGroup {
    public static let builtInName = "group.nz.charlie.neuttsvoice"
    public static func profilePlist(_ data: Data) -> [String: Any]? {
        let start = Data("<?xml".utf8), end = Data("</plist>".utf8)
        guard let s = data.range(of: start), let e = data.range(of: end, in: s.lowerBound..<data.endIndex) else { return nil }
        return try? PropertyListSerialization.propertyList(from: data.subdata(in: s.lowerBound..<e.upperBound), options: [], format: nil) as? [String: Any]
    }
    public static func groups(inProfile data: Data) -> [String] {
        guard let ents = profilePlist(data)?["Entitlements"] as? [String: Any],
              let g = ents["com.apple.security.application-groups"] as? [String] else { return [] }
        return g
    }
    public static var bundlesToInspect: [Bundle] {
        var b=[Bundle.main]; let u=Bundle.main.bundleURL
        if u.pathExtension=="appex" { let h=u.deletingLastPathComponent().deletingLastPathComponent()
            if h.pathExtension=="app", let hb=Bundle(url:h){b.append(hb)} }
        return b
    }
    public static func derivedGroups(bundleID: String?) -> [String] {
        guard let id=bundleID, !id.isEmpty else {return []}
        var out:[String]=[]; func add(_ g:String){if !out.contains(g){out.append(g)}}
        if let r=id.range(of:".voices.") { let app=String(id[..<r.lowerBound]); let team=String(id[r.upperBound...])
            if !team.isEmpty{add("group."+app+"."+team)}; add("group."+app)
        } else if id.hasSuffix(".voices") { add("group."+String(id.dropLast(7))) }
        else { add("group."+id) }
        return out
    }
    public static func gatheredCandidates() -> [String] {
        var out:[String]=[]; func add(_ l:[String]){for g in l where !g.isEmpty && !out.contains(g){out.append(g)}}
        for bundle in bundlesToInspect {
            for key in ["ALTAppGroups","neuttsvoiceAppGroups"] { if let l=bundle.object(forInfoDictionaryKey:key) as? [String]{add(l.filter{$0.localizedCaseInsensitiveContains("neuttsvoice")}.sorted())} }
            if let u=bundle.url(forResource:"embedded",withExtension:"mobileprovision"), let d=try? Data(contentsOf:u){add(groups(inProfile:d).filter{$0.localizedCaseInsensitiveContains("neuttsvoice")}.sorted())}
        }
        for b in bundlesToInspect { add(derivedGroups(bundleID:b.bundleIdentifier)) }
        add([builtInName]); return out
    }
    public static func resolve() -> (id:String,url:URL)? {
        #if os(Linux)
        return nil
        #else
        for id in gatheredCandidates() { if let u=FileManager.default.containerURL(forSecurityApplicationGroupIdentifier:id){return (id,u)} }
        return nil
        #endif
    }
    public static let current:(id:String,url:URL)? = resolve()
}
