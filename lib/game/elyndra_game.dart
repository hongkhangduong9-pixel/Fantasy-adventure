import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ElyndraGame extends FlameGame with ChangeNotifier {
  ElyndraGame();
  ui.Offset player = const ui.Offset(260, 260);
  ui.Offset _facing = const ui.Offset(1,0);
  double hp = 100, stamina = 100, _attackTimer = 0, _hurtTimer=0;
  int level=1, xp=0, wood=0, stone=0, herbs=0, _questIndex=0, _dialogIndex=0;
  double bossHp=180;
  int potions=2;
  String panel='pause';
  int get area => _area;
  int get questIndex => _questIndex;
  bool get won => _won;
  int get solved => _solved.length;
  bool bossActive=false, mapOpen=false, paused=false, dialogueOpen=false, _loaded=false, _won=false;
  final List<Loot> loot=[];
  double joyX=0,joyY=0;
  String toast='', speaker='', dialogue='';
  double _toastTimer=0, _autosave=0;
  final List<Enemy> enemies= <Enemy>[];
  final Set<int> _solved={};
  String get areaName => const ['Rừng Khởi Nguyên','Làng Aster','Rừng Lá Đỏ','Mỏ Thạch Anh','Hồ Sương Lam','Tàn Tích Thiên Thạch'][_area];
  String get bossName => _area==4?'Hộ Vệ Sương Lam':'Kẻ Hút Mạch';
  String get quest => _won?'Chương 1 hoàn thành — Mạch Nguyên đã thức tỉnh':const ['Tìm Nym bên dòng suối','Đến làng Aster gặp Trưởng làng','Điều tra di tích Rừng Lá Đỏ','Khôi phục máy móc ở Mỏ Thạch Anh','Khám phá nguồn năng lượng Hồ Sương Lam','Đến tàn tích và đối đầu Kẻ Hút Mạch'][_questIndex.clamp(0,5).toInt()];
  int get _area => (player.dx/620).floor().clamp(0,5).toInt();
  String get mapDescription => 'Rừng Khởi Nguyên → Làng Aster → Rừng Lá Đỏ → Mỏ Thạch Anh → Hồ Sương Lam → Tàn Tích Thiên Thạch\n\nBạn đang ở: $areaName\nDịch chuyển cổ đại: ${_solved.length}/6';

  @override Future<void> onLoad() async { await super.onLoad(); await _load(); _seedEnemies(); }
  @override void update(double dt) {
    super.update(dt); if(!_loaded||paused||mapOpen||dialogueOpen)return;
    _attackTimer=math.max(0,_attackTimer-dt).toDouble(); _hurtTimer=math.max(0,_hurtTimer-dt).toDouble(); _autosave+=dt; _toastTimer=math.max(0,_toastTimer-dt).toDouble(); if(_toastTimer==0)toast='';
    final move=ui.Offset(joyX,joyY); if(move.distance>0.1){final n=move.distance>1?move/move.distance:move; _facing=n; player+=n*(140*dt); player=ui.Offset(player.dx.clamp(20,3700).toDouble(),player.dy.clamp(20,800).toDouble());}
    stamina=math.min(100,stamina+8*dt).toDouble();
    for(final e in enemies){if(!e.alive)continue; final d=player-e.pos; if(d.distance<230&&d.distance>27){final n=d/d.distance;e.pos+=n*(e.boss?23:42)*dt;} if(d.distance<34&&e.cooldown<=0){e.cooldown=1.15;hp=math.max(0,hp-(e.boss?12:7)).toDouble();_hurtTimer=.2;if(hp<=0){hp=100;player=ui.Offset((_area*620+260).toDouble(),260);_say('Nym','Em đưa bạn về điểm an toàn. Hãy chuẩn bị kỹ hơn rồi thử lại nhé.');}} e.cooldown=math.max(0,e.cooldown-dt).toDouble();}
    if(_autosave>8){_autosave=0;_save();} notifyListeners();
  }
  @override void render(ui.Canvas canvas) {
    super.render(canvas); final viewport=ui.Size(size.x,size.y); if(viewport.isEmpty)return;
    canvas.save(); canvas.clipRect(ui.Rect.fromLTWH(0,0,viewport.width,viewport.height)); canvas.translate(viewport.width/2-player.dx,viewport.height/2-player.dy);
    canvas.drawRect(ui.Rect.fromLTWH(0,0,3720,820),ui.Paint()..color=_ground(_area));
    for(int x=0;x<3720;x+=48){for(int y=0;y<820;y+=48){final a=(x*31+y*17)%97; final color=a<4?const ui.Color(0x443c4e3e):a<8?const ui.Color(0x443393b0):const ui.Color(0x22222222); canvas.drawRect(ui.Rect.fromLTWH((x+((y%3)*7)).toDouble(),(y+((x%4)*4)).toDouble(),3,3),ui.Paint()..color=color);}}
    // path and six distinct, connected landmarks
    canvas.drawRRect(ui.RRect.fromRectAndRadius(ui.Rect.fromLTWH(30,360,3660,82),const ui.Radius.circular(35)),ui.Paint()..color=const ui.Color(0xffbca879));
    for(int i=0;i<6;i++){final cx=i*620+310; _drawLandmark(canvas,cx); canvas.drawCircle(ui.Offset(cx.toDouble(),395),32,ui.Paint()..color=const ui.Color(0xffd8bd68)); canvas.drawCircle(ui.Offset(cx.toDouble(),395),23,ui.Paint()..color=const ui.Color(0xff4b8f7a));}
    for(int i=0;i<75;i++){final x=(i*137+53)%3700,y=(i*83+71)%800; if((y-400).abs()<78)continue; final shade=_foliage(i); canvas.drawRect(ui.Rect.fromLTWH(x.toDouble()+8,y.toDouble()+18,8,18),ui.Paint()..color=const ui.Color(0xff594432)); canvas.drawRect(ui.Rect.fromLTWH(x.toDouble(),y.toDouble()+7,24,17),ui.Paint()..color=shade); canvas.drawRect(ui.Rect.fromLTWH(x.toDouble()+5,y.toDouble(),16,23),ui.Paint()..color=shade); canvas.drawRect(ui.Rect.fromLTWH(x.toDouble()+6,y.toDouble()+3,5,5),ui.Paint()..color=const ui.Color(0x557fffff));} for(final item in loot){if(!item.taken){final color=item.kind=='wood'?const ui.Color(0xffd5a15c):item.kind=='stone'?const ui.Color(0xffa8c4c2):item.kind=='herb'?const ui.Color(0xff8fce80):const ui.Color(0xffd77fa3);canvas.drawRect(ui.Rect.fromCenter(center:item.pos,width:11,height:11),ui.Paint()..color=color);canvas.drawRect(ui.Rect.fromCenter(center:item.pos,width:15,height:15),ui.Paint()..style=ui.PaintingStyle.stroke..strokeWidth=2..color=const ui.Color(0xff263c39));}}
    for(int i=0;i<18;i++){final x=(i*211+480).toDouble(), y=270.0+(i%5)*80; canvas.drawRRect(ui.RRect.fromRectAndRadius(ui.Rect.fromLTWH(x,y,24,18),const ui.Radius.circular(4)),ui.Paint()..color=const ui.Color(0xffb47b4c));}
    for(final e in enemies){if(e.alive){_drawEnemy(canvas,e);}}
    for(var i=0;i<6;i++){final npcX=i*620+270.0; if(i==0||i==1||i==2||i==3||i==4){_drawNpc(canvas,ui.Offset(npcX,330),i);}}
    _drawPlayer(canvas); canvas.restore();
  }
  void _drawEnemy(ui.Canvas c, Enemy e){final x=e.pos.dx,y=e.pos.dy; final body=e.boss?const ui.Color(0xff83548f):const ui.Color(0xffba5949); final edge=ui.Paint()..color=const ui.Color(0xff372b38); c.drawRect(ui.Rect.fromCenter(center:e.pos+const ui.Offset(0,5),width:e.boss?38:20,height:e.boss?36:19),edge); c.drawRect(ui.Rect.fromCenter(center:e.pos+const ui.Offset(0,1),width:e.boss?32:16,height:e.boss?30:15),ui.Paint()..color=body); c.drawRect(ui.Rect.fromLTWH(x-(e.boss?10:5),y-(e.boss?18:9),e.boss?7:4,4),ui.Paint()..color=const ui.Color(0xffffd478)); c.drawRect(ui.Rect.fromLTWH(x+2,y-(e.boss?18:9),e.boss?7:4,4),ui.Paint()..color=const ui.Color(0xffffd478)); if(e.boss){c.drawRect(ui.Rect.fromLTWH(x-31,y-31,62*(e.hp/180),5),ui.Paint()..color=const ui.Color(0xffe34d67));}}
  void _drawNpc(ui.Canvas c,ui.Offset p,int kind){final coat=kind==0?const ui.Color(0xff4f8d9a):kind==1?const ui.Color(0xffc59855):kind==4?const ui.Color(0xff799fbd):const ui.Color(0xff6a9474); final q=ui.Paint(); c.drawRect(ui.Rect.fromCenter(center:p+const ui.Offset(0,4),width:18,height:18),q..color=coat); c.drawRect(ui.Rect.fromCenter(center:p+const ui.Offset(0,-10),width:14,height:12),q..color=const ui.Color(0xffe8c79b)); c.drawRect(ui.Rect.fromLTWH(p.dx-9,p.dy-18,18,4),q..color=const ui.Color(0xff342f2a)); c.drawRect(ui.Rect.fromLTWH(p.dx-2,p.dy-11,3,2),q..color=const ui.Color(0xff342f2a));}
  ui.Color _ground(int a)=>const [ui.Color(0xff477d55),ui.Color(0xff72935b),ui.Color(0xff547849),ui.Color(0xff787064),ui.Color(0xff527b83),ui.Color(0xff766b78)][a];
  ui.Color _foliage(int i)=>const [[ui.Color(0xff3f8550),ui.Color(0xff51a15d),ui.Color(0xff39774d)],[ui.Color(0xff6e9b5f),ui.Color(0xff91ad67),ui.Color(0xff618450)],[ui.Color(0xffa04e48),ui.Color(0xffc36b56),ui.Color(0xff823e46)],[ui.Color(0xff686d70),ui.Color(0xff87908b),ui.Color(0xff4b5a58)],[ui.Color(0xff477d87),ui.Color(0xff639ba0),ui.Color(0xff3c6877)],[ui.Color(0xff706677),ui.Color(0xff98839a),ui.Color(0xff564e68)]][_area][i%3];
  void _drawLandmark(ui.Canvas c,int x){final a=(x/620).floor(); final color=_ground(a); c.drawRRect(ui.RRect.fromRectAndRadius(ui.Rect.fromLTWH((x-72).toDouble(),300,144,75),const ui.Radius.circular(8)),ui.Paint()..color=const ui.Color(0xff744f3d)); c.drawRect(ui.Rect.fromLTWH((x-83).toDouble(),282,166,22),ui.Paint()..color=a==2?const ui.Color(0xff9d4148):a==4?const ui.Color(0xff557f8b):const ui.Color(0xffa27755)); c.drawRect(ui.Rect.fromLTWH((x-11).toDouble(),334,22,41),ui.Paint()..color=color); c.drawRect(ui.Rect.fromLTWH((x-4).toDouble(),343,8,32),ui.Paint()..color=const ui.Color(0xff382f2a)); if(a==0){c.drawCircle(ui.Offset(x.toDouble()+95,400),25,ui.Paint()..color=const ui.Color(0xff428dac));} if(a==3){for(int j=0;j<3;j++){c.drawRect(ui.Rect.fromLTWH((x-50+j*50).toDouble(),255,25,18),ui.Paint()..color=const ui.Color(0xffc9b7a1));}}}
  void _drawPlayer(ui.Canvas c){final p=ui.Paint(); c.drawOval(ui.Rect.fromCenter(center:player+const ui.Offset(0,10),width:22,height:9),p..color=const ui.Color(0x55000000)); c.drawRect(ui.Rect.fromCenter(center:player+const ui.Offset(0,1),width:17,height:23),p..color=_hurtTimer>0?const ui.Color(0xffffdddd):const ui.Color(0xff3975ad)); c.drawRect(ui.Rect.fromLTWH(player.dx-8,player.dy-5,5,9),p..color=const ui.Color(0xff72c7a0)); c.drawRect(ui.Rect.fromLTWH(player.dx-3,player.dy-16,3,3),p..color=const ui.Color(0xff252526)); c.drawRect(ui.Rect.fromCenter(center:player+const ui.Offset(0,-14),width:16,height:15),p..color=const ui.Color(0xffe9bd91)); c.drawRect(ui.Rect.fromLTWH(player.dx-9,player.dy-23,18,6),p..color=const ui.Color(0xff594135)); c.drawRect(ui.Rect.fromCenter(center:player+ui.Offset(_facing.dx*13,_facing.dy*13),width:4,height:14),p..color=const ui.Color(0xffe7dfc7));}

  void attack(){if(_attackTimer>0||dialogueOpen)return;_attackTimer=.35; int hit=0; for(final e in enemies){if(e.alive&&(e.pos-player).distance<72){e.hp-=32;if(e.boss)bossHp=e.hp;hit++; if(e.hp<=0){e.alive=false;xp+=e.boss?100:15;_drop(e.boss?8:2); if(e.boss){bossActive=false;_won=true;_questIndex=5;_say('Nym','Mạch Nguyên đã sáng lại! Nhưng dòng chảy ấy... còn kéo dài ra ngoài thung lũng.');}}}} if(hit==0&&_nearBoss())toast='Áp sát quái rồi tấn công!'; else toast='Đánh trúng!'; _changed();}
  bool _nearBoss()=>enemies.any((e)=>e.boss&&e.alive&&(e.pos-player).distance<300);
  void usePotion(){if(potions<=0){toast='Đã hết bình mạch';_changed();return;} if(hp>=100){toast='Sinh lực đang đầy';_changed();return;}potions--;hp=math.min(100,hp+45).toDouble();toast='Dùng bình mạch · +45 HP';_changed();}
  void dodge(){if(stamina<15){toast='Không đủ thể lực';return;} stamina-=15;player+=_facing*90;toast='Né tránh';_changed();}
  void cast(String skill){final cost=skill=='goi_set'?35:skill=='hut'?15:12;if(stamina<cost){toast='Không đủ thể lực';return;}stamina-=cost;int hit=0;for(final e in enemies){if(e.alive&&(e.pos-player).distance<(skill=='goi_set'?145:110)){e.hp-=skill=='hut'?38:skill=='goi_set'?55:26;if(e.boss)bossHp=e.hp;hit++;if(e.hp<=0){e.alive=false;xp+=e.boss?100:15;_drop(2);if(e.boss){bossActive=false;_won=true;_say('Nym','Lõi Mạch Nguyên đã hồi phục! Câu trả lời đang chờ ở vùng đất xa hơn.');}}}}toast=hit>0?'Kỹ năng trúng mục tiêu!':skill=='hut'?'Hút điện tích — thử vào gần cơ quan cổ đại':'Phóng điện!';_changed();}
  void interact(){for(final item in loot){if(!item.taken&&(item.pos-player).distance<58){item.taken=true;switch(item.kind){case 'wood': wood++; break; case 'stone': stone++; break; case 'herb': herbs++; break; case 'potion': potions++; break;}toast='Nhặt được ${item.label}';_changed();return;}} if(dialogueOpen){advanceDialogue();return;} final a=_area;if(a==0&&_questIndex==0){_questIndex=1;_say('Nym','Mình là Nym. Mạch Nguyên trong thung lũng đang tắt dần. Đưa mình tới làng nhé!');}else if(a==1&&_questIndex==1){_questIndex=2;_say('Trưởng làng','Những dòng sáng cổ đã yếu đi. Hãy tìm di tích phía rừng đỏ và xem điều gì làm chúng tắc nghẽn.');}else if(a==2&&_questIndex==2){_questIndex=3;_solved.add(2);stamina=100;_say('Nym','Di tích trao cho bạn Hút. Hãy dùng nó lên lõi sáng để rút năng lượng nhiễu.');}else if(a==3&&_questIndex==3){_questIndex=4;_solved.add(3);_say('Nhà nghiên cứu','Mạch đã nối lại! Kỹ năng Đẩy có thể truyền xung qua các công tắc kim loại.');}else if(a==4&&_questIndex==4){_questIndex=5;_solved.add(4);bossActive=true;final e=enemies.firstWhere((e)=>e.boss);e.pos=player+const ui.Offset(125,0);_say('Nym','Kẻ Hút Mạch đang ở tàn tích! Hộ vệ hồ đã trao Gọi Sét cho bạn.');}else if(a==5&&_questIndex>=5&&!_won){bossActive=true;_say('Kẻ Hút Mạch','Dòng chảy thuộc về ta.');}else if(a==5&&_won){_say('Nym','Cảm ơn bạn đã giúp Aster. Những dòng sáng ngoài thung lũng đang gọi chúng ta.');}else if(a==1){_say('Thợ rèn','Gỗ $wood • đá $stone. Nhặt vật liệu trong rừng để chế tạo dụng cụ.');}else{_say('Nym','Hãy khám phá quanh đây. Thùng gỗ có thể cho bạn vật liệu; sinh vật đỏ sẽ đuổi theo nếu đến gần.');} _changed();}
  void advanceDialogue(){_dialogIndex++;if(_dialogIndex>=2){dialogueOpen=false;overlays.remove('dialogue');}else{dialogue='Đường phía trước nối đến $areaName. Hãy quan sát dấu mốc và dùng kỹ năng khi cần.';} _changed();}
  void _say(String who,String text){speaker=who;dialogue=text;dialogueOpen=true;overlays.add('dialogue');}
  void openPanel(String page){panel=page;mapOpen=page=='map';paused=true;overlays.add('menu');notifyListeners();}
  void closePanel(){mapOpen=false;paused=false;overlays.remove('menu');notifyListeners();}
  void toggleMap(){if(paused){closePanel();}else{openPanel('map');}}
  void togglePause(){if(paused){closePanel();}else{openPanel('pause');}}
  void joyStart(DragStartDetails d)=>_setJoy(d.localPosition); void joyMove(DragUpdateDetails d)=>_setJoy(d.localPosition);void _setJoy(ui.Offset p){final center=const ui.Offset(65,65),v=p-center;joyX=(v.dx/42).clamp(-1,1).toDouble();joyY=(v.dy/42).clamp(-1,1).toDouble();notifyListeners();}void joyEnd(){joyX=joyY=0;notifyListeners();}
  void _seedEnemies(){if(enemies.isNotEmpty)return; for(int i=0;i<18;i++){loot.add(Loot(ui.Offset((i*197+130).toDouble(),(i*113+190).toDouble()), i%6==0?'potion':i%3==0?'herb':i%2==0?'wood':'stone'));} for(int i=0;i<21;i++){final area=(i%5);enemies.add(Enemy(ui.Offset((area*620+410+(i%3)*48).toDouble(),(300+(i%4)*58).toDouble()),area==4?55:35));}enemies.add(Enemy(const ui.Offset(3450,400),180,boss:true));}
  void _drop(int n){wood+=n~/2;stone+=n~/2;herbs+=1;while(xp>=level*60){xp-=level*60;level++;hp=100;toast='Cấp lên!';}}
  void _changed(){_toastTimer=1.7;notifyListeners();_save();}
  void _save()async{final p=await SharedPreferences.getInstance();await p.setDouble('p_x',player.dx);await p.setDouble('p_y',player.dy);await p.setDouble('hp',hp);await p.setDouble('stamina',stamina);await p.setInt('level',level);await p.setInt('xp',xp);await p.setInt('quest',_questIndex);await p.setInt('wood',wood);await p.setInt('stone',stone);await p.setInt('herbs',herbs);await p.setInt('potions',potions);await p.setBool('won',_won);await p.setStringList('solved',_solved.map((e)=>'$e').toList());}
  Future<void> _load()async{final p=await SharedPreferences.getInstance();player=ui.Offset(p.getDouble('p_x')??player.dx,p.getDouble('p_y')??player.dy);hp=p.getDouble('hp')??hp;stamina=p.getDouble('stamina')??stamina;level=p.getInt('level')??level;xp=p.getInt('xp')??xp;_questIndex=p.getInt('quest')??0;wood=p.getInt('wood')??0;stone=p.getInt('stone')??0;herbs=p.getInt('herbs')??0;potions=p.getInt('potions')??potions;_won=p.getBool('won')??false;_solved.addAll((p.getStringList('solved')??[]).map(int.parse));_loaded=true;notifyListeners();}
}
class Enemy { Enemy(this.pos,this.hp,{this.boss=false});ui.Offset pos;double hp,cooldown=0;bool alive=true,boss; }
class Loot {
  Loot(this.pos, this.kind);
  final ui.Offset pos;
  final String kind;
  bool taken = false;
  String get label => switch (kind) { 'wood' => 'Gỗ Tần Bì', 'stone' => 'Đá Mạch', 'herb' => 'Thảo dược', _ => 'Bình Mạch' };
}
