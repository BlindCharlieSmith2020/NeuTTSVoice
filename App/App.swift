
import SwiftUI
import AVFoundation
@main struct NeuTTSVoiceApp: App { var body:some Scene{ WindowGroup{ ContentView() } } }
struct ContentView: View {
    @StateObject private var downloader=ModelDownloader()
    @State private var token=""
    @State private var diagnostics=""
    @State private var testText="Hello from NeuTTS Voice. The quick brown fox jumps over the lazy dog."
    @State private var selectedVoice=VoiceCatalog.voices[0].id
    @State private var speaking=false
    var body:some View{
        NavigationStack{
            Form{
                Section("NeuTTS Voice 0.1.0 build 1"){
                    Text("NeuTTS Mini 1: NeuTTS Open License 1.1 (not OSI; commercial use limited above the licence revenue threshold). Runtime code from neuphonic/neutts under same licence; parts Apache-2.0/BSD as upstream notices state. Weights are gated on Hugging Face: you accept Neuphonic terms and use your own read token. Nothing is bundled.")
                    Text(Engine.shared.modelReady ? "Model downloaded and visible." : "Model not downloaded yet, or shared container missing. Install with iLoader so App Groups survive; do not use LiveContainer for a VoiceOver voice.")
                }
                Section("Model download (ship-empty, nothing bundled)"){
                    Text("NeuTTS weights are gated. First accept Neuphonic terms at huggingface.co/neuphonic/neutts-mini-1, create a read token at huggingface.co/settings/tokens, paste it here. It is used only for this download and is not stored or bundled.")
                    SecureField("Hugging Face read token",text:$token)
                    Button(downloader.busy ? "Downloading, please wait" : "Download model") {
                        Task{ await downloader.download(files:VoiceCatalog.files, token:token) }
                    }.disabled(downloader.busy)
                    Text(downloader.status).accessibilityLabel("Download status: "+downloader.status)
                }
                Section("Test a voice"){
                    Picker("Voice",selection:$selectedVoice){
                        ForEach(VoiceCatalog.voices){ v in Text(v.name).tag(v.id) }
                    }
                    TextField("Test text",text:$testText,axis:.vertical)
                    Button(speaking ? "Speaking" : "Speak test") { speakTest() }.disabled(speaking)
                }
                Section("Diagnostics"){
                    Button("Show diagnostics"){ diagnostics=ModelStore.diagnostics(files:VoiceCatalog.files) }
                    if !diagnostics.isEmpty{ Text(diagnostics).textSelection(.enabled) }
                }
                Section("Use in VoiceOver"){
                    Text("After download: Settings, Accessibility, VoiceOver, Speech, Voices, choose a NeuTTS Voice voice. If only the placeholder shows, restart the device once - iOS caches the voice list. Rate changes pitch too, like classic voices.")
                }
            }.navigationTitle("NeuTTS Voice")
        }
    }
    private func speakTest(){
        speaking=true
        let voice=VoiceCatalog.voice(id:selectedVoice); let text=testText
        DispatchQueue.global(qos:.userInitiated).async{
            let samples=Engine.shared.render(text:text,voice:voice,rate:1,volume:1)
            DispatchQueue.main.async{
                speaking=false
                if samples.isEmpty{ downloader.announce("Test failed: "+(Engine.shared.lastError ?? "no audio. Download the model first.")); return }
                PreviewPlayer.shared.play(samples)
                downloader.announce("Playing test with \(voice.name).")
            }
        }
    }
}
final class PreviewPlayer {
    static let shared=PreviewPlayer()
    private let engine=AVAudioEngine(); private let player=AVAudioPlayerNode()
    private let format=AVAudioFormat(standardFormatWithSampleRate:24000,channels:1)!
    private var started=false
    func play(_ samples:[Float]){
        if !started{ engine.attach(player); engine.connect(player,to:engine.mainMixerNode,format:format); try? engine.start(); started=true }
        guard let buffer=AVAudioPCMBuffer(pcmFormat:format,frameCapacity:AVAudioFrameCount(samples.count)) else{return}
        buffer.frameLength=AVAudioFrameCount(samples.count)
        samples.withUnsafeBufferPointer{ buffer.floatChannelData![0].update(from:$0.baseAddress!,count:samples.count) }
        player.stop(); player.scheduleBuffer(buffer); player.play()
    }
}
