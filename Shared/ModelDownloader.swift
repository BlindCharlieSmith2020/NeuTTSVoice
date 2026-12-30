
import Foundation
#if canImport(UIKit)
import UIKit
#endif
public final class ModelDownloader: NSObject, ObservableObject, URLSessionDownloadDelegate {
    @Published public var status="Not downloaded yet."
    @Published public var busy=false
    private var session:URLSession!
    private var continuation:CheckedContinuation<URL,Error>?
    private var lastAnnounced = -1
    private var currentName=""
    public override init(){ super.init(); session=URLSession(configuration:.default,delegate:self,delegateQueue:nil) }
    public func announce(_ text:String){
        DispatchQueue.main.async{ self.status=text
            #if canImport(UIKit)
            UIAccessibility.post(notification:.announcement, argument:text)
            #endif
        }
    }
    public func download(files:[ModelFile], token:String?) async {
        if busy{return}; DispatchQueue.main.async{self.busy=true}
        defer{ DispatchQueue.main.async{self.busy=false} }
        ModelStore.ensureDirectory()
        for (i,f) in files.enumerated() {
            if ModelStore.present(f){ announce("\(f.name) already downloaded, \(i+1) of \(files.count)."); continue }
            announce("Downloading \(f.name), file \(i+1) of \(files.count), about \(f.approxBytes/1_000_000) megabytes.")
            currentName=f.name; lastAnnounced = -1
            do{
                var req=URLRequest(url:URL(string:f.url)!)
                if let token, !token.isEmpty, URL(string:f.url)?.host=="huggingface.co" { req.setValue("Bearer "+token, forHTTPHeaderField:"Authorization") }
                let tmp:URL=try await withCheckedThrowingContinuation{ cont in
                    continuation=cont; session.downloadTask(with:req).resume()
                }
                let dest=ModelStore.url(f.name)
                try? FileManager.default.removeItem(at:dest)
                try FileManager.default.moveItem(at:tmp,to:dest)
                if !ModelStore.present(f){
                    let got=ModelStore.size(f.name); try? FileManager.default.removeItem(at:dest)
                    throw NSError(domain:"download",code:2,userInfo:[NSLocalizedDescriptionKey:"\(f.name) arrived too small: \(got) bytes, expected about \(f.approxBytes) - probably a sign-in or error page, not the model."])
                }
                announce("\(f.name) done, \(ModelStore.size(f.name)/1_000_000) megabytes.")
            }catch{
                if !f.required {
                    announce("Optional \(f.name) skipped: \(error.localizedDescription) Continuing with the rest.")
                    continue
                }
                announce("Download failed for \(f.name): \(error.localizedDescription) Check connection, check token and accepted terms, then tap Download again; finished files are kept.")
                return
            }
        }
        announce("All model files downloaded. Now open Settings, Accessibility, VoiceOver, Speech, Voices and choose a NeuTTS Voice voice. If only the placeholder shows, restart the device once.")
    }
    public func urlSession(_ session:URLSession, downloadTask:URLSessionDownloadTask, didWriteData bytesWritten:Int64, totalBytesWritten:Int64, totalBytesExpectedToWrite:Int64){
        guard totalBytesExpectedToWrite>0 else{return}
        let pct=Int(totalBytesWritten*100/totalBytesExpectedToWrite)
        if pct/10 != lastAnnounced/10 { lastAnnounced=pct; announce("\(currentName) \(pct) percent.") }
    }
    public func urlSession(_ session:URLSession, downloadTask:URLSessionDownloadTask, didFinishDownloadingTo location:URL){
        if let http=downloadTask.response as? HTTPURLResponse, http.statusCode>=400 {
            continuation?.resume(throwing:NSError(domain:"download",code:http.statusCode,userInfo:[NSLocalizedDescriptionKey:"Server said \(http.statusCode)."])); continuation=nil; return
        }
        let keep=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        do{ try FileManager.default.moveItem(at:location,to:keep); continuation?.resume(returning:keep) }
        catch{ continuation?.resume(throwing:error) }
        continuation=nil
    }
    public func urlSession(_ session:URLSession, task:URLSessionTask, didCompleteWithError error:Error?){
        if let error{ continuation?.resume(throwing:error); continuation=nil }
    }
}
