
import Foundation
public enum VoiceCatalog {
    public static let prefix="nz.charlie.neuttsvoice.voice."
    // 20 stock voices (upstream README table). Voice files + voices.json
    // (exact recording transcripts) download in-app from upstream repo.
    public static let voices:[VoiceInfo]=[
        ("arthur","Arthur","en",false),("nora","Nora","en",true),
        ("jonas","Jonas","de",false),("lena","Lena","de",true),
        ("javier","Javier","es",false),("valeria","Valeria","es",true),
        ("camille","Camille","fr",true),("louis","Louis","fr",false),("elise","Elise","fr",true),
        ("giulia","Giulia","it",true),("luca","Luca","it",false),
        ("haruka","Haruka","ja",true),("ren","Ren","ja",false),
        ("minji","Minji","ko",true),("junho","Junho","ko",false),
        ("rafael","Rafael","pt",false),("sofia","Sofia","pt",true),
        ("wei","Wei","zh",false),("lin","Lin","zh",true),("jun","Jun","zh",false),
    ].map{ VoiceInfo(id:prefix+$0.0,name:"NeuTTS "+$0.1,language:$0.2,female:$0.3,file:$0.0+".mtv",summary:"NeuTTS Mini 1 \($0.1), language \($0.2).") }
    public static let placeholder=VoiceInfo(id:prefix+"placeholder",name:"NeuTTS Voice (download model)",language:"en",female:false,file:"",summary:"Open NeuTTS Voice, accept Neuphonic terms on Hugging Face, paste your read token, download model.")
    public static func voice(id:String)->VoiceInfo{ voices.first{$0.id==id} ?? voices[0] }
    public static let files:[ModelFile]={
        var f=[
          ModelFile(name:"neutts-backbone-q8_0.gguf",url:"https://huggingface.co/neuphonic/neutts-mini-1/resolve/main/neutts-backbone-q8_0.gguf",approxBytes:54083840,required:true,minBytes:40000000),
          ModelFile(name:"neutts-decoder-q8_0.gguf",url:"https://huggingface.co/neuphonic/neutts-mini-1/resolve/main/neutts-decoder-q8_0.gguf",approxBytes:24452704,required:true,minBytes:18000000),
          ModelFile(name:"config.json",url:"https://huggingface.co/neuphonic/neutts-mini-1/resolve/main/config.json",approxBytes:209,required:false,minBytes:50),
          ModelFile(name:"voices.json",url:"https://raw.githubusercontent.com/neuphonic/neutts/main/neutts/voices/voices.json",approxBytes:3713,required:true,minBytes:1000),
        ]
        for v in voices {
            f.append(ModelFile(name:v.file,url:"https://raw.githubusercontent.com/neuphonic/neutts/main/neutts/voices/"+v.file,approxBytes:90000,required:true,minBytes:10000))
        }
        return f
    }()
    /// Exact recording transcript for a voice, from downloaded voices.json.
    /// Handles {name:{text|transcript|voice_text:...}} and [{name|speaker:...,text:...}] shapes.
    public static func voiceText(_ slug:String)->String?{
        guard let data=try? Data(contentsOf:ModelStore.url("voices.json")),
              let obj=try? JSONSerialization.jsonObject(with:data) else { return slug=="arthur" ? "People look, but no one ever finds it." : nil }
        func text(in dict:[String:Any])->String?{
            for k in ["text","transcript","voice_text","voiceText","prompt","sentence"] { if let s=dict[k] as? String{return s} }
            return nil
        }
        if let dict=obj as? [String:Any] {
            if let entry=dict[slug] as? [String:Any]{ return text(in:entry) }
            if let s=dict[slug] as? String{ return s }
            for key in ["voices","speakers"] { if let sub=dict[key] as? [String:Any], let e=sub[slug] as? [String:Any]{ return text(in:e) } }
        }
        if let arr=obj as? [[String:Any]] {
            for e in arr { if (e["name"] as? String)==slug || (e["speaker"] as? String)==slug || (e["id"] as? String)==slug { return text(in:e) } }
        }
        return slug=="arthur" ? "People look, but no one ever finds it." : nil
    }
}
