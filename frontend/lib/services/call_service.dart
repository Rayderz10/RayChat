import 'package:jitsi_meet_flutter_sdk/jitsi_meet_flutter_sdk.dart';
import 'package:frontend/models/user.dart';
import 'package:frontend/services/api_service.dart';

class CallService {
  CallService._internal();
  static final CallService instance = CallService._internal();

  final _jitsiMeet = JitsiMeet();

  void startCall({required User otherUser, bool isVideo = true, required User currentUser}) {
    // Kirim sinyal ke penerima via backend
    ApiService.instance.sendCallSignal(otherUser.id, isVideo);
    // Kita tidak joinRoom di sini, tapi menunggu sinyal balik di HomeScreen
  }

  void joinRoom({required User otherUser, required User currentUser, bool isVideo = true}) {
    // Membuat Nama Ruangan Unik berdasarkan ID kedua user (diurutkan agar sama di kedua sisi)
    List<String> ids = [currentUser.id, otherUser.id];
    ids.sort();
    String roomName = "RayChat_${ids[0]}_${ids[1]}";

    var options = JitsiMeetConferenceOptions(
      room: roomName,
      configOverrides: {
        "startWithAudioMuted": false,
        "startWithVideoMuted": !isVideo,
        "prejoinPageEnabled": false, // Langsung masuk tanpa konfirmasi kamera
        "disableDeepLinking": true,
      },
      featureFlags: {
        "unwelcome.page.enabled": false,
        "prejoinPage.enabled": false, // Menghilangkan layar "Join"
        "welcomePage.enabled": false,
        "lobbyMode.enabled": false, // Mematikan fitur ruang tunggu
        "resolution": 360,
      },
      userInfo: JitsiMeetUserInfo(
        displayName: currentUser.username,
        email: currentUser.email,
      ),
    );

    _jitsiMeet.join(options);
  }
}
