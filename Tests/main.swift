
import Foundation
var failures=0
func check(_ cond:Bool,_ name:String){ print((cond ? "PASS " : "FAIL ")+name); if !cond{failures+=1} }
check(TextChunker.chunks("Hello world. How are you today? Fine thanks.").count>=1,"chunker basic")
check(TextChunker.chunks(String(repeating:"word ",count:200)).allSatisfy{$0.count<=190},"chunker cap")
let ssml=SSMLText("<speak><prosody rate=\"150%\" volume=\"-6dB\">Hello &amp; welcome<break time=\"300ms\"/>again</prosody></speak>")
check(abs(ssml.rate-1.5)<0.01,"ssml rate")
check(ssml.segments.count==2 && ssml.segments[0].pauseMs==300,"ssml break")
check(AudioFix.apply([Float](repeating:0.5,count:2400),rate:2,volume:1).count==1200,"rate resample")
check(AppGroup.derivedGroups(bundleID:"nz.charlie.neuttsvoice.voices.TEAM123").first=="group.nz.charlie.neuttsvoice.TEAM123","appgroup derive")
check(!VoiceCatalog.voices.isEmpty && VoiceCatalog.files.allSatisfy{$0.url.hasPrefix("https://")},"catalogue https")
check(VoiceCatalog.voices.count==20,"20 voices")
check(VoiceCatalog.voiceText("arthur") != nil,"arthur transcript fallback")
print(failures==0 ? "ALL TESTS PASSED" : "\(failures) FAILURES")
exit(failures==0 ? 0 : 1)
