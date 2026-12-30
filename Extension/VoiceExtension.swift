
import AVFoundation
import Foundation
public final class AudioUnitFactory: NSObject, AUAudioUnitFactory {
    public func beginRequest(with context:NSExtensionContext){}
    @objc public func createAudioUnit(with componentDescription:AudioComponentDescription) throws -> AUAudioUnit {
        try VoiceAudioUnit(componentDescription:componentDescription, options:[])
    }
}
public final class VoiceAudioUnit: AVSpeechSynthesisProviderAudioUnit {
    private var outputBus:AUAudioUnitBus; private var busArray:AUAudioUnitBusArray!
    private let lock=NSLock(); private var pending:[Float]=[]; private var readIndex=0
    private var finished=true; private var generation=0; private var requests=0
    private let queue=DispatchQueue(label:"nz.charlie.neuttsvoice.synth",qos:.userInitiated)
    @objc public override init(componentDescription:AudioComponentDescription, options:AudioComponentInstantiationOptions=[]) throws {
        let format=AVAudioFormat(commonFormat:.pcmFormatFloat32,sampleRate:24000,channels:1,interleaved:false)!
        outputBus=try AUAudioUnitBus(format:format)
        try super.init(componentDescription:componentDescription,options:options)
        busArray=AUAudioUnitBusArray(audioUnit:self,busType:.output,busses:[outputBus])
        report("extension launched, model \(Engine.shared.modelReady ? "ready" : "missing")")
    }
    private func report(_ text:String){
        if let id=AppGroup.current?.id { UserDefaults(suiteName:id)?.set(text+" at \(Date())",forKey:"extensionReport") }
    }
    public override var outputBusses:AUAudioUnitBusArray{busArray}
    public override var speechVoices:[AVSpeechSynthesisProviderVoice]{
        get{
            let ready=Engine.shared.modelReady
            report("voices listed, model \(ready ? "ready" : "missing"), container \(AppGroup.current?.id ?? "none")")
            let list=ready ? VoiceCatalog.voices : [VoiceCatalog.placeholder]
            return list.map{ v in
                let voice=AVSpeechSynthesisProviderVoice(name:v.name,identifier:v.id,primaryLanguages:[v.languages[0]],supportedLanguages:v.languages)
                voice.gender=v.female ? .female : .male; voice.version="0.1.1"; return voice
            }
        } set{}
    }
    public override func synthesizeSpeechRequest(_ req:AVSpeechSynthesisProviderRequest){
        let voice=VoiceCatalog.voice(id:req.voice.identifier)
        let ssml=SSMLText(req.ssmlRepresentation)
        lock.lock(); generation+=1; let gen=generation; requests+=1; let first=requests==1
        pending.removeAll(); readIndex=0; finished=false; lock.unlock()
        var pieces:[SpeechSegment]=[]
        for seg in ssml.segments {
            let parts=TextChunker.chunks(seg.text)
            for (i,p) in parts.enumerated(){ pieces.append(SpeechSegment(text:p,pauseMs:i==parts.count-1 ? seg.pauseMs:0)) }
            if parts.isEmpty && seg.pauseMs>0{pieces.append(SpeechSegment(text:"",pauseMs:seg.pauseMs))}
        }
        if pieces.allSatisfy({$0.text.isEmpty}) && first {
            pieces=[SpeechSegment(text:Engine.shared.modelReady ? "Hello, this is \(voice.name)." : "Open the NeuTTS Voice app and download the model first.",pauseMs:0)]
        }
        let rate=ssml.rate, volume=ssml.volume
        queue.async{ [weak self] in
            guard let self else{return}
            for (i,piece) in pieces.enumerated(){
                if !self.isCurrent(gen){return}
                var audio:[Float]=[]
                if !piece.text.isEmpty {
                    audio=Engine.shared.render(text:piece.text, voice:voice, rate:rate, volume:volume)
                    if audio.isEmpty{ self.report("render failed: "+(Engine.shared.lastError ?? "unknown")) }
                }
                if piece.pauseMs>0{ audio+=AudioFix.silence(ms:piece.pauseMs) }
                self.append(audio.isEmpty ? AudioFix.silence(ms:10) : audio, gen:gen, done:i==pieces.count-1)
            }
            if pieces.isEmpty{ self.append(AudioFix.silence(ms:10),gen:gen,done:true) }
        }
    }
    private func isCurrent(_ g:Int)->Bool{lock.lock();defer{lock.unlock()};return g==generation}
    private func append(_ s:[Float],gen:Int,done:Bool){lock.lock();if gen==generation{pending+=s;if done{finished=true}};lock.unlock()}
    public override func cancelSpeechRequest(){lock.lock();generation+=1;pending.removeAll();readIndex=0;finished=true;lock.unlock();Engine.shared.cancel()}
    public override var internalRenderBlock:AUInternalRenderBlock{
        return { [unowned self] flags,_,frameCount,_,outputData,_,_ in
            let buffers=UnsafeMutableAudioBufferListPointer(outputData)
            guard let raw=buffers[0].mData else{return noErr}
            let out=raw.assumingMemoryBound(to:Float.self); let frames=Int(frameCount)
            self.lock.lock()
            let avail=self.pending.count-self.readIndex; let n=min(avail,frames)
            if n>0{ self.pending.withUnsafeBufferPointer{out.update(from:$0.baseAddress!+self.readIndex,count:n)}; self.readIndex+=n }
            if self.readIndex>=self.pending.count && self.finished {
                buffers[0].mDataByteSize=UInt32(n*MemoryLayout<Float>.size)
                flags.pointee = .offlineUnitRenderAction_Complete
                self.pending.removeAll(); self.readIndex=0
            } else {
                if n<frames{(out+n).update(repeating:0,count:frames-n)}
                buffers[0].mDataByteSize=UInt32(frames*MemoryLayout<Float>.size)
            }
            self.lock.unlock(); return noErr
        }
    }
}
