#include "capi.h"
#include "ai.hpp"
#include "battle.hpp"
#include "campaign.hpp"
#include "intro.hpp"
#include "save.hpp"
#include "story.hpp"
#include <nge1/cutscene.hpp>
#include <nge1/i18n.hpp>
#include <nge1/loop.hpp>
#include <string>
using namespace ngame;
struct NGEGame {
  Battle battle; SimpleAI enemy; nge1::FixedLoop loop; nge1::Cutscene intro; nge1::CutscenePlayer player;
  nge1::Strings strings; nge1::Lang lang = nge1::Lang::En; int phase = NGE_PHASE_INTRO; std::string scratch;
  LevelRunner runner; bool paused = false, casted = false; SaveData save; bool dirty = false; bool counted = false; Difficulty diff = Difficulty::Normal; Weather weather = Weather::Clear; int battleId = 0;
};
static void addUiStrings(nge1::Strings& s) {
  using nge1::Lang;
  struct T { const char* k; const char* v[5]; };   // en, ar, kmr, zh, tr  (kmr/zh/tr pending native review)
  static const T t[] = {
    {"unit.0", {"Miner", "عامل تعدين", "Kanker", "矿工", "Madenci"}},
    {"unit.1", {"Swordsman", "سيّاف", "Şûrvan", "剑士", "Kılıç Ustası"}},
    {"unit.2", {"Archer", "رامي", "Tîrvan", "弓箭手", "Okçu"}},
    {"unit.3", {"Knight", "فارس", "Siwar", "骑士", "Şövalye"}},
    {"unit.4", {"Musketeer", "مسلّح ببندقية", "Tifingvan", "火枪手", "Tüfekçi"}},
    {"hero.0", {"Dara", "دارا", "Dara", "达拉", "Dara"}},
    {"hero.1", {"Rizgar", "رزگار", "Rizgar", "里兹加", "Rizgar"}},
    {"hero.2", {"Sorana", "سورانا", "Sorana", "索拉娜", "Sorana"}},
    {"hero.3", {"Halim", "هاليم", "Halîm", "哈利姆", "Halim"}},
    {"hero.4", {"Lin", "لين", "Lin", "林", "Lin"}},
    {"hero.5", {"Tomris", "تومريس", "Tomris", "托米丽丝", "Tomris"}},
    {"ability.0", {"Raised Banner", "الراية العالية", "Ala Bilind", "高举战旗", "Yükselen Sancak"}},
    {"ability.1", {"The One Shot", "الطلقة الواحدة", "Gule-yek", "一发入魂", "Tek Atış"}},
    {"ability.2", {"Charge", "الاقتحام", "Êriş", "冲锋", "Hücum"}},
    {"ability.3", {"Portable Cannon", "المدفع المحمول", "Topa Hilgirtî", "便携火炮", "Taşınabilir Top"}},
    {"ability.4", {"Unbroken Formation", "التشكيل المنيع", "Rêzbenda Nehilweşî", "坚阵", "Kırılmaz Düzen"}},
    {"ability.5", {"Whirlwind", "العاصفة", "Bahoz", "旋风", "Kasırga"}},
    {"obj.0", {"Destroy the enemy statue", "دمّر تمثال العدو", "Peykerê dijmin hilweşîne", "摧毁敌方雕像", "Düşman heykelini yık"}},
    {"obj.1", {"Survive until the time runs out", "اصمد حتى ينتهي الوقت", "Heta dem diqede li ber xwe bide", "坚持到时间结束", "Süre bitene kadar hayatta kal"}},
    {"obj.2", {"Defend your statue", "احمِ تمثالك", "Peykerê xwe biparêze", "守住你的雕像", "Heykelini savun"}},
    {"obj.3", {"Defeat the enemy hero", "اقضِ على بطل العدو", "Lehengê dijmin têk bibe", "击败敌方英雄", "Düşman kahramanı yen"}},
    {"obj.4", {"Storm the Sun Palace", "اقتحم قصر الشمس", "Êrişî Qesra Rojê bike", "攻入太阳宫", "Güneş Sarayı'na saldır"}},
    {"ch.0", {"Ashes", "الرماد", "Xîv", "灰烬", "Kül"}}, {"ch.1", {"The Mountain", "الجبل", "Çiya", "群山", "Dağ"}},
    {"ch.2", {"Iron", "الحديد", "Hesin", "钢铁", "Demir"}}, {"ch.3", {"Thunder", "الرعد", "Birûsk", "雷霆", "Gök Gürültüsü"}},
    {"ch.4", {"The Steppes", "السهوب", "Deşt", "草原", "Bozkır"}}, {"ch.5", {"Jade", "اليشم", "Yeşim", "翡翠", "Yeşim"}},
    {"ch.6", {"The Throne", "العرش", "Text", "王座", "Taht"}},
    {"brief.0", {"Dara flees the burning palace with a handful of survivors. Learn to command, and protect the banner.", "يهرب دارا من القصر المحترق مع ناجين قلائل. تعلّم القيادة واحمِ الراية.", "Dara bi çend rizgarbûyan ji qesra şewitî direve. Fermandariyê hîn bibe û alê biparêze.", "达拉带着寥寥几名幸存者逃出燃烧的宫殿。学会指挥，守住战旗。", "Dara, yanan saraydan birkaç hayatta kalanla kaçar. Komuta etmeyi öğren ve sancağı koru."}},
    {"brief.1", {"The mountain clans hold the passes. Rizgar searches for his lost sister, and an alliance can be won.", "قبائل الجبل تحرس المضائق. رزگار يبحث عن أخته المفقودة، وقد يُكسب حلف.", "Eşîrên çiyê derbasgehan diparêzin. Rizgar li xwişka xwe ya windabûyî digere û hevpeymanî dikare were bidestxistin.", "山地部族把守着隘口。里兹加在寻找失踪的妹妹，结盟或许可行。", "Dağ klanları geçitleri tutuyor. Rizgar kayıp kız kardeşini arıyor; bir ittifak kazanılabilir."}},
    {"brief.2", {"The Iron Marches block the road. Sorana has broken with her duke and joins the banner.", "دوقيات الحديد تسدّ الطريق. سورانا تنشق عن دوقها وتنضم إلى الراية.", "Dûqîtiyên Hesin rê digirin. Sorana ji dûqê xwe qut dibe û tevlî alê dibe.", "钢铁公国封锁了道路。索拉娜与公爵决裂，加入战旗麾下。", "Demir Dukalıkları yolu kesiyor. Sorana dükünden ayrılıp sancağa katılıyor."}},
    {"brief.3", {"The Thunder Guild offers guns for loyalty. Halim Vos has seen what Evelin does with them.", "نقابة الرعد تعرض البنادق مقابل الولاء. هاليم ڤوس رأى ما تفعله بها إيڤلين.", "Komeleya Birûskê çek li ber dilsoziyê pêşkêş dike. Halîm Vos dîtiye Evelin bi wan çi dike.", "雷霆行会以枪炮换取效忠。哈利姆·沃斯见过伊芙琳用它们做了什么。", "Gök Gürültüsü Loncası sadakat karşılığında silah sunuyor. Halim Vos, Evelin'in onlarla ne yaptığını gördü."}},
    {"brief.4", {"The khanates tear each other apart. Tomris joins you, but someone in the Legion is a traitor.", "الخانات تتمزق بالحروب. تومريس تنضم إليك، لكن في الفيلق من يخون.", "Xanîtî li hev diqetin. Tomris tevlî te dibe, lê yek di Lejyonê de xayîn e.", "各汗国互相撕咬。托米丽丝加入你，但军团里有叛徒。", "Hanlıklar birbirini parçalıyor. Tomris sana katılıyor ama Lejyon'da bir hain var."}},
    {"brief.5", {"The walled cities of the Jade Courts. Lin Xiao reveals that the Black Prince is a puppet.", "مدن بلاط اليشم المحصنة. لين شياو تكشف أن الأمير الأسود دمية.", "Bajarên bi sûr ên Dîwanên Yeşim. Lin Xiao eşkere dike ku Mîrê Reş kuklek e.", "翡翠朝廷的城墙之城。林晓揭露黑王子只是一个傀儡。", "Yeşim Saraylarının surlu şehirleri. Lin Xiao, Kara Prens'in bir kukla olduğunu açığa çıkarır."}},
    {"brief.6", {"The last war for the Sun Palace. Narin must decide with you what becomes of the banner.", "الحرب الأخيرة على قصر الشمس. على نارين أن تقرر معك مصير الراية.", "Şerê dawî ji bo Qesra Rojê. Narîn divê bi te re biryar bide ka çi bi alê tê.", "争夺太阳宫的最后一战。娜琳必须与你一同决定战旗的命运。", "Güneş Sarayı için son savaş. Narin, sancağın akıbetine seninle birlikte karar vermeli."}},
    {"ui.campaign", {"Campaign", "الحملة", "Kampanya", "战役", "Kampanya"}},
    {"ui.side", {"Side missions", "مهام جانبية", "Mîsyonên alî", "支线任务", "Yan görevler"}},
    {"ui.hero", {"Hero", "البطل", "Lehengê", "英雄", "Kahraman"}},
    {"ui.difficulty", {"Difficulty", "الصعوبة", "Dijwarî", "难度", "Zorluk"}},
    {"ui.easy", {"Easy", "سهل", "Hêsan", "简单", "Kolay"}}, {"ui.normal", {"Normal", "عادي", "Asayî", "普通", "Normal"}}, {"ui.hard", {"Hard", "صعب", "Dijwar", "困难", "Zor"}},
    {"ui.tap_continue", {"Tap to continue", "المس الشاشة للمتابعة", "Ji bo berdewamiyê bitikîne", "点击继续", "Devam etmek için dokun"}},
    {"obj.5", {"Survive endless waves", "اصمد أمام موجات لا تنتهي", "Li ber pêlên bêdawî li ber xwe bide", "抵御无尽的敌潮", "Sonsuz dalgalara dayan"}},
    {"ui.survival", {"Survival", "وضع البقاء", "Mayîn", "生存模式", "Hayatta Kalma"}},
    {"ui.wave", {"Wave", "الموجة", "Pêl", "波次", "Dalga"}},
    {"ui.best_wave", {"Best wave", "أفضل موجة", "Pêla herî baş", "最佳波次", "En iyi dalga"}},
    {"ui.language", {"Language", "اللغة", "Ziman", "语言", "Dil"}},
    {"ui.volume", {"Volume", "مستوى الصوت", "Deng", "音量", "Ses"}},
    {"tut.0", {"Tap the Miner to buy a worker. Workers bring in gold.", "المس العامل لتشتريه. العمال يجلبون الذهب.", "Li Kankerê bitikîne da karker bikî. Karker zêr tînin.", "点击矿工来购买工人，工人负责采金。", "İşçi almak için Madenciye dokun. İşçiler altın getirir."}},
    {"tut.1", {"Now buy a Swordsman to defend your statue.", "الآن اشترِ سيّافاً ليحمي تمثالك.", "Niha Şûrvanekî bikire da peykerê te biparêze.", "现在购买一名剑士来守护雕像。", "Şimdi heykelini korumak için bir Kılıç Ustası al."}},
    {"tut.2", {"Build an army. Knights beat archers, archers beat swordsmen, swordsmen beat knights.", "ابنِ جيشاً. الفرسان يهزمون الرماة، والرماة يهزمون السيّافين، والسيّافون يهزمون الفرسان.", "Artêşekê ava bike. Siwar Tîrvanan, Tîrvan Şûrvanan û Şûrvan Siwaran têk dibin.", "组建军队：骑士克弓箭手，弓箭手克剑士，剑士克骑士。", "Bir ordu kur. Şövalye okçuyu, okçu kılıç ustasını, kılıç ustası şövalyeyi yener."}},
    {"tut.3", {"Tap your hero's button to use their ability when the fight begins.", "المس زر بطلك لاستخدام قدرته عندما يبدأ القتال.", "Dema şer dest pê dike bişkoka lehengê xwe bitikîne da şiyana wî bikar bînî.", "战斗打响时，点击英雄按钮释放技能。", "Savaş başlayınca yeteneği kullanmak için kahramanının düğmesine dokun."}},
    {"tut.4", {"Destroy the enemy statue to win. Drag to look around, pinch to zoom.", "دمّر تمثال العدو لتفوز. اسحب للتنقل واضغط بإصبعين للتكبير.", "Ji bo serkeftinê peykerê dijmin hilweşîne. Ji bo gerê bikişîne, ji bo mezinkirinê bi du tilî bitikîne.", "摧毁敌方雕像即可获胜。拖动查看四周，双指缩放。", "Kazanmak için düşman heykelini yık. Etrafa bakmak için sürükle, yakınlaştırmak için kıstır."}},
    {"ui.pause", {"Paused", "إيقاف مؤقت", "Rawestandî", "已暂停", "Duraklatıldı"}},
    {"ui.resume", {"Resume", "استئناف", "Berdewam bike", "继续", "Devam et"}},
    {"ui.to_menu", {"Back to menu", "العودة إلى القائمة", "Vegere menuyê", "返回菜单", "Menüye dön"}},
    {"abil.d.0", {"Allies nearby deal 35% more damage and move 20% faster for 8 seconds.", "الحلفاء القريبون يوجّهون ضرراً أكبر بنسبة 35% ويتحركون أسرع بنسبة 20% لمدة 8 ثوانٍ.", "Hevalbendên nêzîk 35% zêdetir zirarê didin û 20% zûtir diçin, 8 çirkeyan.", "附近盟友伤害提高35%、移动加快20%，持续8秒。", "Yakındaki müttefikler 8 saniye boyunca %35 daha fazla hasar verir ve %20 daha hızlı hareket eder."}},
    {"abil.d.1", {"One shot that deals 180 damage to the nearest enemy in range.", "طلقة واحدة تسبب 180 ضرراً لأقرب عدو في المدى.", "Gulleyek ku 180 zirarê dide nêzîktirîn dijmin di nav rêzê de.", "一发子弹，对射程内最近的敌人造成180点伤害。", "Menzildeki en yakın düşmana 180 hasar veren tek atış."}},
    {"abil.d.2", {"Gallops 80% faster and hits 60% harder for 4 seconds.", "تنطلق أسرع بنسبة 80% وتضرب أقوى بنسبة 60% لمدة 4 ثوانٍ.", "4 çirkeyan 80% zûtir dirome û 60% hêzdartir lê dixe.", "冲锋速度提高80%，攻击力提高60%，持续4秒。", "4 saniye boyunca %80 daha hızlı koşar ve %60 daha sert vurur."}},
    {"abil.d.3", {"A cannon blast: 90 damage to every enemy around the target.", "قذيفة مدفع: 90 ضرراً لكل عدو حول الهدف.", "Gulleya topê: 90 zirar ji her dijminê li dora armancê re.", "炮击：对目标周围所有敌人造成90点伤害。", "Top atışı: hedefin çevresindeki her düşmana 90 hasar."}},
    {"abil.d.4", {"Nearby allies take 4 less damage from every hit for 8 seconds.", "الحلفاء القريبون يتلقون ضرراً أقل بمقدار 4 من كل ضربة لمدة 8 ثوانٍ.", "Hevalbendên nêzîk 8 çirkeyan ji her lêdanê 4 zirar kêmtir distînin.", "附近盟友每次受击减少4点伤害，持续8秒。", "Yakındaki müttefikler 8 saniye boyunca her vuruştan 4 daha az hasar alır."}},
    {"abil.d.5", {"Strikes every enemy around her for 70 damage and moves faster.", "تضرب كل عدو حولها بـ 70 ضرراً وتتحرك أسرع.", "70 zirarê li her dijminê li dora xwe dide û zûtir diçe.", "对周围所有敌人造成70点伤害，并加快移动。", "Etrafındaki her düşmana 70 hasar verir ve daha hızlı hareket eder."}},
    {"stat.hp", {"Health", "الصحة", "Tendirustî", "生命", "Can"}}, {"stat.dmg", {"Damage", "الضرر", "Zirar", "伤害", "Hasar"}}, {"stat.range", {"Range", "المدى", "Rêz", "射程", "Menzil"}}, {"stat.speed", {"Speed", "السرعة", "Lez", "速度", "Hız"}}, {"stat.cd", {"Cooldown", "إعادة الشحن", "Vegerîn", "冷却", "Bekleme"}},
    {"ui.play", {"Play", "العب", "Bilîze", "开始游戏", "Oyna"}}, {"ui.settings", {"Settings", "الإعدادات", "Mîheng", "设置", "Ayarlar"}}, {"ui.back", {"Back", "رجوع", "Vegere", "返回", "Geri"}},
    {"ui.credits", {"Credits", "المساهمون", "Beşdar", "制作名单", "Emekler"}}, {"ui.choose_hero", {"Choose your hero", "اختر بطلك", "Lehengê xwe hilbijêre", "选择你的英雄", "Kahramanını seç"}},
    {"ui.select", {"Select", "اختيار", "Hilbijêre", "选择", "Seç"}}, {"ui.selected", {"Selected", "مختار", "Hatiye hilbijartin", "已选择", "Seçili"}},
    {"set.music", {"Music", "الموسيقى", "Muzîk", "音乐", "Müzik"}}, {"set.sfx", {"Sound effects", "المؤثرات الصوتية", "Efektên dengî", "音效", "Ses efektleri"}},
    {"set.narration", {"Story narration", "سرد القصة بصوت", "Vegotina çîrokê", "剧情旁白", "Hikâye anlatımı"}}, {"set.narration_vol", {"Narrator volume", "صوت الراوي", "Dengê vegêr", "旁白音量", "Anlatıcı sesi"}},
    {"set.haptics", {"Vibration", "الاهتزاز", "Lerzîn", "震动", "Titreşim"}}, {"set.saver", {"Battery saver (30 fps)", "توفير البطارية (30 إطاراً)", "Parastina bataryayê (30 fps)", "省电模式（30帧）", "Pil tasarrufu (30 fps)"}},
    {"set.reset", {"Erase all progress", "حذف كل التقدم", "Hemû pêşkeftinê jê bibe", "清除所有进度", "Tüm ilerlemeyi sil"}}, {"set.reset_confirm", {"Erase all progress? This cannot be undone.", "حذف كل التقدم؟ لا يمكن التراجع.", "Hemû pêşkeftinê jê bibe? Vegera wê tuneye.", "清除所有进度？此操作无法撤销。", "Tüm ilerleme silinsin mi? Bu geri alınamaz."}},
    {"set.no_voice", {"Narration voice not available for this language on this device: text only.", "لا يتوفر صوت الراوي لهذه اللغة على هذا الجهاز: النص فقط.", "Dengê vegêr ji bo vê zimanê li vê amûrê tune ye: tenê nivîs.", "此设备上没有该语言的旁白语音：仅显示文字。", "Bu dilde anlatıcı sesi bu cihazda yok: yalnızca metin."}},
    {"set.credits_text", {"Banner of Ashes\nA game by NIKA Global Innovations\nEngine: NGE1", "راية الرماد\nلعبة من NIKA Global Innovations\nالمحرك: NGE1", "Ala Xwelîyê\nLîstikek ji NIKA Global Innovations\nMotor: NGE1", "灰烬之旗\nNIKA Global Innovations 出品\n引擎：NGE1", "Küllerin Sancağı\nNIKA Global Innovations oyunu\nMotor: NGE1"}},
    {"chapter.begin", {"Begin", "ابدأ", "Dest pê bike", "出发", "Başla"}},
    {"title", {"Banner of Ashes", "راية الرماد", "Ala Xwelîyê", "灰烬之旗", "Küllerin Sancağı"}},
    {"ui.decide", {"Choose your path", "اختر طريقك", "Rêya xwe hilbijêre", "选择你的道路", "Yolunu seç"}},
    {"ui.continue", {"Continue", "متابعة", "Berdewam", "继续", "Devam"}},
    {"ui.the_end", {"The End", "النهاية", "Dawî", "终", "Son"}},
    {"epi.0", {"The captain's banner is saved, and Dara learns what it costs to carry it.", "نجت راية القائد، ويتعلم دارا كم يكلّف حملها.", "Ala fermandar hat parastin, û Dara fêr dibe ku hilgirtina wê çiqas giran e.", "队长的战旗保住了，达拉明白了扛起它要付出什么。", "Kaptanın sancağı kurtuldu ve Dara onu taşımanın bedelini öğrendi."}},
    {"epi.1", {"The mountain clans open their passes, and Rizgar finds the first trace of his sister.", "تفتح قبائل الجبل مضائقها، ويجد رزگار أول أثر لأخته.", "Eşîrên çiyê derbasgehên xwe vedikin û Rizgar yekem şopa xwişka xwe dibîne.", "山地部族打开了隘口，里兹加找到了妹妹的第一条线索。", "Dağ klanları geçitlerini açtı ve Rizgar kız kardeşinin ilk izini buldu."}},
    {"epi.2", {"Sorana lays down her duke's colours and takes up the banner.", "تضع سورانا ألوان دوقها وتحمل الراية.", "Sorana rengên dûqê xwe datîne û alê hildigire.", "索拉娜放下公爵的旗色，扛起了这面战旗。", "Sorana dükünün renklerini bırakıp sancağı üstleniyor."}},
    {"epi.3", {"The guild's secret is out. Halim watches the smoke rise and says nothing.", "انكشف سرّ النقابة. يراقب هاليم الدخان يتصاعد ولا يقول شيئاً.", "Sira komelê derket. Halîm dûmanê dibîne û tiştekî nabêje.", "行会的秘密泄露了。哈利姆望着升起的黑烟，一言不发。", "Loncanın sırrı ortaya çıktı. Halim yükselen dumanı izliyor, tek söz etmiyor."}},
    {"epi.4", {"The khanate breaks. Tomris rides beside you, and someone behind you is writing letters.", "ينكسر الخانات. تسير تومريس إلى جانبك، وخلفك من يكتب الرسائل.", "Xanîtî diperişe. Tomris li kêleka te siwar dibe, û li pişt te kesek name dinivîse.", "汗国崩溃了。托米丽丝与你并骑，而你身后有人在写信。", "Hanlık çöküyor. Tomris yanında at sürüyor, arkanda ise biri mektup yazıyor."}},
    {"epi.5", {"In the jade courts Lin Xiao shows you the proof: the Black Prince is a puppet, and Narin is the heir.", "في بلاط اليشم تريك لين شياو الدليل: الأمير الأسود دمية، ونارين هي الوريثة.", "Li Dîwanên Yeşim Lin Xiao delîlê nîşanî te dide: Mîrê Reş kuklek e û Narîn mirasgir e.", "在翡翠朝廷，林晓向你出示证据：黑王子是傀儡，娜琳才是继承人。", "Yeşim Saraylarında Lin Xiao kanıtı gösteriyor: Kara Prens bir kukla, varis ise Narin."}},
    {"dec.0.prompt", {"Captain Kawa's last map shows three roads. Which will Dara take?", "خريطة الكابتن كاوة الأخيرة تُظهر ثلاث طرق. أيها يسلك دارا؟", "Nexşeya dawî ya Kaptan Kawa sê rê nîşan dide. Dara kîjanê bigire?", "卡瓦队长留下的最后一张地图显示三条路。达拉该走哪一条？", "Kaptan Kawa'nın son haritası üç yol gösteriyor. Dara hangisini seçmeli?"}},
    {"dec.0.1", {"To the Iron Marches: demand their oath by force.", "إلى دوقيات الحديد: انتزع قسمهم بالقوة.", "Ber bi Dûqîtiyên Hesin: bi zorê sonda wan bistîne.", "前往钢铁公国：以武力逼迫他们宣誓。", "Demir Dukalıklarına: yeminlerini zorla al."}},
    {"dec.0.2", {"To the mountains: ask the clans for allies.", "إلى الجبال: اطلب الحلفاء من القبائل.", "Ber bi çiyan: ji eşîran hevalbend bixwaze.", "前往群山：向部族寻求盟友。", "Dağlara: klanlardan müttefik iste."}},
    {"dec.0.3", {"Nowhere: burn the royal archive so no one can claim the throne.", "إلى لا مكان: احرق الأرشيف الملكي كي لا يدّعي أحد العرش.", "Nikaribe tu derê: arşîva padîşah bişewitîne da kes nikaribe text bixwaze.", "哪里也不去：烧毁王室档案，让谁也无法宣称王座。", "Hiçbir yere: kraliyet arşivini yak, kimse tahtı talep edemesin."}},
    {"dec.1.prompt", {"The clans offer an alliance, for a price.", "تعرض القبائل حلفاً، لكن بثمن.", "Eşîr hevpeymanî pêşkêş dikin, lê bi bihayekî.", "部族提出结盟，但要付出代价。", "Klanlar bir ittifak öneriyor, ama bir bedeli var."}},
    {"dec.1.1", {"Take their chiefs' sons as hostages.", "خذ أبناء زعمائهم رهائن.", "Kurên serokên wan bike girtî.", "扣押他们首领的儿子作人质。", "Reislerinin oğullarını rehin al."}},
    {"dec.1.2", {"Swear to return the lands the Empire took.", "أقسم أن تعيد الأراضي التي أخذتها الإمبراطورية.", "Sond bixwe ku axên Împaratoriyê girtine vegerînî.", "发誓归还帝国夺走的土地。", "İmparatorluğun aldığı toprakları iade edeceğine yemin et."}},
    {"dec.1.3", {"Refuse, and take the pass by fire.", "ارفض، واستولِ على المضيق بالنار.", "Red bike û derbasgehê bi agir bigire.", "拒绝，并用烈火夺下隘口。", "Reddet ve geçidi ateşle ele geçir."}},
    {"dec.2.prompt", {"The Thunder Guild's foundries lie in your hands.", "مسابك نقابة الرعد صارت في يدك.", "Hesinkarxaneyên Komeleya Birûskê di destê te de ne.", "雷霆行会的铸炮厂落到了你手中。", "Gök Gürültüsü Loncasının dökümhaneleri elinde."}},
    {"dec.2.1", {"Seize the foundries and arm the Legion.", "استولِ على المسابك وسلّح الفيلق.", "Hesinkarxaneyan bigire û Lejyonê çekdar bike.", "夺取铸炮厂，武装军团。", "Dökümhaneleri ele geçir, Lejyonu silahlandır."}},
    {"dec.2.2", {"Publish the secret so every people can defend itself.", "انشر السر ليتمكن كل شعب من الدفاع عن نفسه.", "Sirê belav bike da her gel xwe biparêze.", "公开这个秘密，让每个民族都能自卫。", "Sırrı yayımla, her halk kendini savunabilsin."}},
    {"dec.2.3", {"Blow up the foundries so no one can use them.", "فجّر المسابك كي لا يستعملها أحد.", "Hesinkarxaneyan biteqîne da kes nikaribe bikar bîne.", "炸毁铸炮厂，让谁也无法使用。", "Dökümhaneleri havaya uçur, kimse kullanamasın."}},
    {"dec.3.prompt", {"Narin, the true heir, stands before you.", "نارين، الوريثة الحقيقية، تقف أمامك.", "Narîn, mirasgira rastîn, li ber te radiwestê.", "真正的继承人娜琳站在你面前。", "Gerçek varis Narin karşında duruyor."}},
    {"dec.3.1", {"Crown her at once; the Empire needs a ruler.", "توّجها فوراً، فالإمبراطورية تحتاج حاكماً.", "Yekser tac li serê wê bike; Împaratorî hewceyî serwerekî ye.", "立刻为她加冕，帝国需要统治者。", "Hemen tac giydir; imparatorluğun bir hükümdara ihtiyacı var."}},
    {"dec.3.2", {"Let her call a council of all six peoples.", "دعها تدعو مجلساً يضم الشعوب الست.", "Bila meclîsa şeş gelan bang bike.", "让她召集六个民族的议会。", "Altı halkın meclisini toplamasına izin ver."}},
    {"dec.3.3", {"Let her burn the Sun Throne: an end to empires.", "دعها تحرق عرش الشمس: نهاية الإمبراطوريات.", "Bila Textê Rojê bişewitîne: dawiya împaratoriyan.", "让她焚毁太阳王座：终结一切帝国。", "Güneş Tahtı'nı yakmasına izin ver: imparatorlukların sonu."}},
    {"end.0.title", {"The Crown", "التاج", "Tac", "王冠", "Taç"}},
    {"end.0.text", {"The banner flies over a united Zerwan, held together by iron. Order returns, and so does fear. Peace lasts as long as the Empress's army stands.", "ترفرف الراية فوق زيروان الموحّدة التي يربطها الحديد. يعود النظام ويعود الخوف معه. يدوم السلام ما دام جيش الإمبراطورة قائماً.", "Ala li ser Zerwana yekgirtî dihejê, ku bi hesin hatiye girêdan. Nîzam vedigere, tirs jî. Aşitî heta ku artêşa Împaratorê li ser piyan be dimîne.", "战旗飘扬在被钢铁维系的统一泽尔万之上。秩序回来了，恐惧也回来了。只要女皇的军队还在，和平就会持续。", "Sancak, demirle bir arada tutulan birleşik Zerwan'ın üzerinde dalgalanıyor. Düzen geri geldi, korku da. Barış, İmparatoriçe'nin ordusu ayakta durdukça sürer."}},
    {"end.1.title", {"The Covenant", "الميثاق", "Peyman", "盟约", "Ahit"}},
    {"end.1.text", {"Six peoples share one table. The banner is folded and set beside the Sun Throne, which no one sits on alone. Peace is slow, and it holds.", "ست شعوب تتشارك طاولة واحدة. تُطوى الراية وتوضع بجانب عرش الشمس الذي لا يجلس عليه أحد وحده. السلام بطيء، لكنه يدوم.", "Şeş gel li ser maseyekê rûdinin. Ala tê pêçan û li kêleka Textê Rojê tê danîn, ku kes bi tena serê xwe li ser rûnanê. Aşitî hêdî ye, lê dimîne.", "六个民族共坐一张桌。战旗被折起，放在无人能独自坐上的太阳王座旁。和平来得缓慢，却能长久。", "Altı halk tek bir masada oturuyor. Sancak katlanıp kimsenin tek başına oturmadığı Güneş Tahtı'nın yanına bırakılıyor. Barış yavaş gelir, ama kalıcıdır."}},
    {"end.2.title", {"The Ashes", "الرماد", "Xwelî", "灰烬", "Küller"}},
    {"end.2.text", {"The Sun Palace burns to its foundations. The banner turns to ash, and with it the claim of every crown. Zerwan is free, and no one knows what comes next.", "يحترق قصر الشمس حتى الأساس. تصير الراية رماداً، وتصير معها دعاوى كل التيجان. زيروان حرّة، ولا أحد يعرف ما التالي.", "Qesra Rojê heta bingehê dişewite. Ala dibe xwelî û bi wê re doza her tacê. Zerwan azad e û kes nizane paşê çi dibe.", "太阳宫烧到只剩地基。战旗化为灰烬，所有王冠的宣称也随之化为灰烬。泽尔万自由了，没有人知道接下来会怎样。", "Güneş Sarayı temellerine kadar yanıyor. Sancak küle dönüyor, her tacın iddiası da onunla birlikte. Zerwan özgür ve kimse sırada ne olduğunu bilmiyor."}},
    {"ui.victory", {"Victory", "النصر", "Serkeftin", "胜利", "Zafer"}},
    {"ui.defeat", {"Defeat", "الهزيمة", "Têkçûn", "失败", "Yenilgi"}},
    {"ui.tap_restart", {"Tap to play again", "المس الشاشة للعب مجدداً", "Ji bo dubarekirinê bitikîne", "点击再玩一次", "Tekrar oynamak için dokun"}},
    {"ui.hold_skip", {"Hold to skip", "اضغط مطولاً للتخطي", "Ji bo derbasbûnê dirêj bigire", "长按跳过", "Atlamak için basılı tut"}},
  };
  for (auto& e : t) for (int i = 0; i < 5; ++i) s.set(e.k, (Lang)i, e.v[i]);
}
static void newMatch(NGEGame* g) {
  g->battle = Battle(); g->battle.initMap(); g->battle.rng = 12345u + (uint32_t)g->battleId * 7919u;
  g->battle.spawnHero(0, g->save.selectedHero);
  g->enemy = SimpleAI(); g->enemy.team = 1; g->loop = nge1::FixedLoop(); g->counted = false; g->paused = false; g->casted = false;
  g->runner.start(g->battle, g->enemy, levelDef(g->battleId), &g->save);
  if (g->diff != Difficulty::Normal && !levelDef(g->battleId).boss) g->enemy.setDifficulty(g->diff);            // player's difficulty override
  { Objective o = levelDef(g->battleId).obj; if (o == Objective::Survive || o == Objective::Defend || o == Objective::Endless) g->enemy.maxArmy = 0; }
}
extern "C" {
NGEGame* nge_create(void) {
  auto* g = new NGEGame(); newMatch(g); g->intro = buildIntro(); addIntroStrings(g->strings); addUiStrings(g->strings);
  g->player.play(&g->intro); return g;
}
void nge_destroy(NGEGame* g) { delete g; }
void nge_restart(NGEGame* g) { newMatch(g); g->phase = NGE_PHASE_PLAY; }          // replays the current level
void nge_update(NGEGame* g, double dt) {
  if (g->phase == NGE_PHASE_INTRO) { g->player.update((float)dt); if (g->player.finished()) g->phase = NGE_PHASE_MENU; }
  else if (g->phase == NGE_PHASE_PLAY && !g->paused) {
    g->loop.advance(dt, [&](float step) { g->runner.tick(g->battle, step); g->enemy.tick(g->battle, step); g->battle.tick(step); });
    if (g->battle.winner >= 0) {
      g->phase = NGE_PHASE_OVER;
      if (g->battleId == kSurvivalLevel && g->runner.wave > g->save.bestSurvivalWave) { g->save.bestSurvivalWave = (uint16_t)g->runner.wave; g->dirty = true; }
      if (g->battle.winner == 0 && g->battleId != kSurvivalLevel && !g->counted) { g->counted = true; if (!g->save.isWon(g->battleId)) { g->save.markWon(g->battleId); g->dirty = true; } }
    }
  }
}
void nge_state(NGEGame* g, NGEState* o) {
  const Battle& b = g->battle; bool ha = b.heroEnt[0] != nge1::kNull;
  *o = NGEState{b.statueX[0], b.statueX[1], b.mineX[0], b.mineX[1], (float)b.statueHp[0] / b.statueMax[0], (float)b.statueHp[1] / b.statueMax[1],
                b.time, g->player.time(), b.heroCd[0], b.heroId[0] >= 0 ? heroCooldown(b.heroId[0]) : 1.f, b.hillX0, b.hillX1, g->runner.timeLeft(),
                b.gold[0], b.gold[1], b.winner, g->phase, ha ? 1 : 0, b.heroId[0], (int32_t)b.weather, g->battleId, (int32_t)levelDef(g->battleId).obj, g->runner.wave, (int32_t)g->save.bestSurvivalWave};
}
int32_t nge_units(NGEGame* g, NGEUnit* out, int32_t cap) {
  const Battle& b = g->battle; int32_t n = 0;
  for (auto e : b.units.entities()) {
    if (n >= cap) break; const Unit& u = b.units.get(e); UnitStats s = b.statsOf(u);
    out[n++] = NGEUnit{(int32_t)e, (int32_t)u.type, (int32_t)u.team, (int32_t)u.state, u.moving ? 1 : 0, (int32_t)u.hero, (int32_t)u.buff,
                       b.bodies.get(e).x, (float)b.hp.get(e).hp / s.hp, u.cd > 0 ? s.cooldown - u.cd : -1.f};
  }
  return n;
}
int32_t nge_buy(NGEGame* g, int32_t t) { if (g->phase != NGE_PHASE_PLAY || g->paused || t < 0 || t >= kBuyable) return 0; return g->battle.buy(0, (UnitType)t) ? 1 : 0; }
int32_t nge_cast(NGEGame* g) { if (g->phase == NGE_PHASE_PLAY && !g->paused && g->battle.castHero(0)) { g->casted = true; return 1; } return 0; }
void nge_set_paused(NGEGame* g, int32_t p) { g->paused = p != 0 && g->phase == NGE_PHASE_PLAY; }
int32_t nge_is_paused(NGEGame* g) { return g->paused ? 1 : 0; }
int32_t nge_tutorial_step(NGEGame* g) {
  if (g->phase != NGE_PHASE_PLAY || g->battleId != 0 || g->save.isWon(0)) return -1;
  const Battle& b = g->battle;
  if (b.count(0, UnitType::Miner) < 3) return 0;
  if (b.count(0, UnitType::Swordsman) < 1) return 1;
  if (b.alive(0) - b.count(0, UnitType::Miner) - 1 < 4) return 2;               // swordsmen + others, not counting miners and the hero
  if (!g->casted) return 3;
  return 4;
}
void nge_set_hero(NGEGame* g, int32_t id) { if (id >= 0 && id < kHeroCount) { g->save.selectedHero = (uint8_t)id; g->save.heroMask |= (uint8_t)(1 << id); g->dirty = true; } }
int32_t nge_selected_hero(NGEGame* g) { return g->save.selectedHero; }
void nge_reset_progress(NGEGame* g) { uint8_t lang = g->save.language; g->save = SaveData(); g->save.language = lang; g->dirty = true; g->counted = false; }
void nge_set_difficulty(NGEGame* g, int32_t l) { if (l >= 0 && l <= 2) g->diff = (Difficulty)l; }
void nge_set_weather(NGEGame* g, int32_t w) { if (w >= 0 && w <= 4) { g->weather = (Weather)w; g->battle.weather = g->weather; } }
int32_t nge_poll_events(NGEGame* g, NGEEvent* out, int32_t cap) {
  auto& ev = g->battle.events; int32_t n = 0;
  for (; n < cap && (size_t)n < ev.size(); ++n) out[n] = NGEEvent{ev[n].kind, ev[n].type, ev[n].team, ev[n].flag, ev[n].hero, ev[n].x, ev[n].tx};
  ev.erase(ev.begin(), ev.begin() + n); if (ev.size() > 256) ev.clear(); return n;
}
int32_t nge_save_export(NGEGame* g, uint8_t* out, int32_t cap) { auto b = serialize(g->save); if ((int32_t)b.size() > cap) return 0; for (size_t i = 0; i < b.size(); ++i) out[i] = b[i]; return (int32_t)b.size(); }
int32_t nge_save_import(NGEGame* g, const uint8_t* d, int32_t n) { SaveData s; if (n < 0 || !deserialize(d, (size_t)n, s)) return 0; g->save = s; g->lang = (nge1::Lang)s.language; return 1; }
int32_t nge_save_dirty(NGEGame* g) { bool d = g->dirty; g->dirty = false; return d ? 1 : 0; }
int32_t nge_battles_won(NGEGame* g) { return g->save.wonCount(); }
void nge_skip_intro(NGEGame* g) { if (g->phase == NGE_PHASE_INTRO) { g->player.skip(); g->phase = NGE_PHASE_MENU; } }
int32_t nge_hero_info(int32_t h, int32_t f) { const UnitStats& s = heroStats(h); switch (f) { case 0: return s.hp; case 1: return s.damage; case 2: return (int32_t)(s.range * 10); case 3: return (int32_t)(s.speed * 10); case 4: return (int32_t)heroCooldown(h); case 5: return s.armor; } return 0; }
int32_t nge_level_count(void) { return kLevelCount; }
int32_t nge_level_unlocked(NGEGame* g, int32_t l) { return levelUnlocked(g->save, l) ? 1 : 0; }
int32_t nge_level_won(NGEGame* g, int32_t l) { return g->save.isWon(l) ? 1 : 0; }
int32_t nge_level_chapter(int32_t l) { return levelDef(l).chapter; }
int32_t nge_level_objective(int32_t l) { return (int32_t)levelDef(l).obj; }
int32_t nge_level_is_side(int32_t l) { return levelDef(l).side ? 1 : 0; }
int32_t nge_level_is_boss(int32_t l) { return levelDef(l).boss ? 1 : 0; }
int32_t nge_next_level(NGEGame* g) { return firstUnwon(g->save); }
int32_t nge_survival_unlocked(NGEGame* g) { return levelUnlocked(g->save, kSurvivalLevel) ? 1 : 0; }
int32_t nge_start_survival(NGEGame* g) { return nge_start_level(g, kSurvivalLevel); }
int32_t nge_language(NGEGame* g) { return (int32_t)g->lang; }
int32_t nge_decision_pending(NGEGame* g) { int d = decisionAfterLevel(g->battleId); return (d >= 0 && decisionPending(g->save, g->battleId)) ? d : -1; }
int32_t nge_decide(NGEGame* g, int32_t d, int32_t o) { if (d < 0 || d >= kDecisions || o < 1 || o > 3 || g->save.choices[d] != 0 || !g->save.isWon(decisionLevel(d))) return 0; g->save.choices[d] = (uint8_t)o; g->dirty = true; return 1; }
int32_t nge_choice(NGEGame* g, int32_t d) { return d >= 0 && d < kDecisions ? g->save.choices[d] : 0; }
int32_t nge_ending(NGEGame* g) { return g->save.isWon(kFinalLevel) ? endingFor(g->save) : -1; }
void nge_open_menu(NGEGame* g) { g->phase = NGE_PHASE_MENU; }
int32_t nge_start_level(NGEGame* g, int32_t l) { if (!levelUnlocked(g->save, l)) return 0; g->battleId = l; newMatch(g); g->phase = NGE_PHASE_PLAY; return 1; }
int32_t nge_unit_cost(int32_t t) { return (t < 0 || t >= kBuyable) ? 0 : stats((UnitType)t).cost; }
float nge_intro_alpha(NGEGame* g, int32_t i) { return g->phase == NGE_PHASE_INTRO ? g->player.value((uint32_t)i, nge1::Prop::Alpha) : 0.f; }
float nge_intro_scale(NGEGame* g, int32_t i) { return g->player.value((uint32_t)i, nge1::Prop::Scale, 1.f); }
void nge_set_language(NGEGame* g, int32_t l) { if (l >= 0 && l < (int)nge1::Lang::Count) { g->lang = (nge1::Lang)l; g->save.language = (uint8_t)l; } }
int32_t nge_language_is_rtl(NGEGame* g) { return nge1::langInfo(g->lang).rtl ? 1 : 0; }
const char* nge_text(NGEGame* g, const char* key) { g->scratch = g->strings.get(key, g->lang); return g->scratch.c_str(); }
const char* nge_subtitle(NGEGame* g) { std::string k = g->player.subtitleKey(); g->scratch = k.empty() ? std::string() : g->strings.get(k, g->lang); return g->scratch.c_str(); }
}
