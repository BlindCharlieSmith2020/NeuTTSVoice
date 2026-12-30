
import Foundation
import NeuTTS
public final class Engine {
    public static let shared=Engine()
    public var lastError:String?
    private var model:OpaquePointer?
    private var voices:[String:OpaquePointer]=[:]
    private let lock=NSLock()
    private var cancelled=false
    public var modelReady:Bool{
        ModelStore.present("neutts-backbone-q8_0.gguf") && ModelStore.present("neutts-decoder-q8_0.gguf")
        && ModelStore.present("voices.json") && VoiceCatalog.voices.contains{ModelStore.present($0.file)}
    }
    public func cancel(){ lock.lock(); cancelled=true; lock.unlock() }
    private final class Collector{ var samples:[Float]=[]; var cancelled=false }
    public func render(text:String, voice:VoiceInfo, rate:Double, volume:Double)->[Float]{
        lock.lock(); cancelled=false; lock.unlock()
        // Synthesis itself is serialised by the audio unit queue; model open once.
        do{
            if model==nil{
                guard modelReady else{ lastError="model not downloaded or extension cannot see shared container"; return [] }
                setenv("NEUTTS_TELEMETRY","0",1)
                var options=neutts_options_default()
                let dataPath=Bundle(identifier:"com.neuphonic.NeuTTS")?.path(forResource:"neutts-data",ofType:nil)
                    ?? Bundle.main.path(forResource:"neutts-data",ofType:nil)
                guard let dataPath else{ lastError="neutts-data resource missing from runtime package"; return [] }
                let opened=dataPath.withCString{ data in
                    options.data_dir=data
                    return neutts_model_open(ModelStore.url("neutts-backbone-q8_0.gguf").path,
                                             ModelStore.url("neutts-decoder-q8_0.gguf").path,&options,&model)
                }
                guard opened==NEUTTS_OK else{ lastError=String(cString:neutts_last_error()); return [] }
            }
            guard let model else{return []}
            let slug=String(voice.file.dropLast(4))
            let voicePtr:OpaquePointer
            if let cached=voices[voice.id]{ voicePtr=cached } else {
                guard let vt=VoiceCatalog.voiceText(slug) else{ lastError="no transcript for voice \(slug) in voices.json"; return [] }
                var vp:OpaquePointer?
                let ok=neutts_voice_open(model,ModelStore.url(voice.file).path,vt,voice.language,&vp)
                guard ok==NEUTTS_OK, let vp else{ lastError=String(cString:neutts_last_error()); return [] }
                voices[voice.id]=vp; voicePtr=vp
            }
            let collector=Collector()
            let status=neutts_synthesize_stream(model,voicePtr,text,voice.language,0,{ samples,count,user in
                guard let samples, let user else{return 0}
                let c=Unmanaged<Collector>.fromOpaque(user).takeUnretainedValue()
                if c.cancelled{return 0}
                c.samples.append(contentsOf:UnsafeBufferPointer(start:samples,count:count))
                return 1
            },Unmanaged.passUnretained(collector).toOpaque(),nil)
            guard status==NEUTTS_OK else{ lastError=String(cString:neutts_last_error()); return [] }
            lastError=nil
            return AudioFix.apply(collector.samples,rate:rate,volume:volume)
        }
    }
}
