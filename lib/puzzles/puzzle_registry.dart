import 'circuit_puzzle.dart';
import 'code_puzzle.dart';
import 'conductivity_puzzle.dart';
import 'lightning_rod_puzzle.dart';
import 'puzzle.dart';

/// Danh sách câu đố có bảng riêng. Mã khớp với mã trong dữ liệu map (voltage.json, khóa extras).
/// Thêm câu đố mới: viết class kế thừa Puzzle rồi thêm một dòng vào đây.
/// (Câu đố đẩy khối nằm trong thế giới, xem PushBlockObject trong world/puzzle_objects.dart; câu đố chìa khóa xem key_lock.dart.)
final Map<String, Puzzle> puzzleRegistry = <String, Puzzle>{
  'dry_conduct': const ConductivityPuzzle(
    id: 'dry_conduct',
    title: 'Trụ cách điện',
    story: 'Cánh cổng đá chỉ mở khi điện từ trụ chạy tới được. Điện phải đi qua kim loại, còn chỗ Toàn cầm '
        'hay đứng thì phải cách điện, không thì Toàn bị giật. Chọn ô rồi chọn vật liệu, sau đó Hút điện.',
    slots: [
      ConductivitySlot('Dây nối từ trụ', true),
      ConductivitySlot('Tay cầm', false),
      ConductivitySlot('Cầu nối thứ hai', true),
      ConductivitySlot('Chân đế', false),
    ],
  ),
  'quarry_circuit': const CircuitPuzzle(id: 'quarry_circuit', title: 'Bảng mạch thợ mỏ'),
  'swamp_rods': const LightningRodPuzzle(id: 'swamp_rods', title: 'Bia cột thu lôi'),
  'quarry_code': const CodePuzzle(
    id: 'quarry_code',
    title: 'Khóa mật khẩu',
    code: '3768',
    clue: 'Bốn con số. Dân cũ để lại bốn tờ ghi chép: hai ở Rừng Khô, một ở Mỏ Đá và một ở Đầm Lầy Sấm. '
        'Đọc đủ cả bốn rồi tính.',
  ),
};
