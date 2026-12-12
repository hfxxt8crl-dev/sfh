#include "intro.hpp"
namespace ngame {
using namespace nge1;
struct Scene { float a, b; const char* key; };
static const Scene kScenes[] = {
  {0, 10, "intro.1"}, {10, 25, "intro.2"}, {25, 40, "intro.3"}, {40, 52, "intro.4"},
  {52, 65, "intro.5"}, {65, 80, "intro.6"}, {80, 100, "intro.7"}, {100, 115, "intro.8"},
};
Cutscene buildIntro() {
  Cutscene c; c.duration = 120.f;
  for (uint32_t i = 0; i < 8; ++i) {                 // one ink-drawing layer per scene, cross-faded
    const Scene& s = kScenes[i];
    c.tracks.push_back({i, Prop::Alpha, Ease::Smooth,
      {{s.a, 0.f}, {s.a + 1.5f, 1.f}, {s.b - 1.f, 1.f}, {s.b + 0.5f, 0.f}}});
    c.tracks.push_back({i, Prop::Scale, Ease::Linear, {{s.a, 1.0f}, {s.b, 1.08f}}});   // slow push-in
    c.subs.push_back({s.a + 1.f, s.b - 0.5f, s.key});
  }
  c.audio.push_back({0.f, "music.intro"}); c.audio.push_back({40.f, "sfx.first_shot"});
  c.audio.push_back({80.f, "sfx.fire"});   c.audio.push_back({100.f, "music.dawn"});
  // scene 9 (115-120s): camera descends into the first level; handled by the game state switch.
  return c;
}
void addIntroStrings(Strings& s) {
  struct L { const char* k; const char* en; const char* ar; const char* kmr; const char* zh; const char* tr; };
  static const L t[] = {
    {"intro.1", "A thousand years ago, Zerwan was nothing but seven rivers fighting over the land.",
                "قبل ألف عام، لم تكن زيروان إلا سبعة أنهار تتقاتل على الأرض.",
     "Hezar sal berê, Zerwan ne ji heft çemên ku li ser axê şer dikirin pê ve tiştek bû.",
     "一千年前，泽尔万不过是七条为土地而争斗的河流。",
     "Bin yıl önce Zerwan, toprak için savaşan yedi nehirden başka bir şey değildi."},
    {"intro.2", "Then came Aurian, with a banner dipped in the soil of seven wars. Whoever carried it never fell, so long as their army stood.",
                "ثم جاءت أوريان ومعها راية غُمست في تراب سبع حروب. من حملها لم يسقط ما دام جيشه واقفاً.",
     "Paşê Aurian hat, bi ala ku di axa heft şeran de hatibû şuştin. Kî ew hilgirta nedikete, heta artêşa wî li ser piyan bûya.",
     "后来奥里安来了，带着一面浸过七场战争泥土的旗帜。只要军队还站着，执旗者就不会倒下。",
     "Sonra Aurian geldi; yanında yedi savaşın toprağına batırılmış bir sancak vardı. Onu taşıyan, ordusu ayakta durdukça yenilmezdi."},
    {"intro.3", "A thousand years of peace, and a thousand years of gold.", "ألف سنة من السلام، وألف سنة من الذهب.",
     "Hezar sal aşitî, û hezar sal zêr.",
     "千年的和平，千年的黄金。",
     "Bin yıl barış, bin yıl altın."},
    {"intro.4", "But gold breeds greed, and greed invented thunder.", "لكن الذهب يلد الجشع، والجشع اخترع الرعد.",
     "Lê zêr çavsorî çêdike, û çavsoriyê birûsk afirand.",
     "但黄金滋生贪婪，而贪婪发明了雷霆。",
     "Ama altın hırs doğurur, hırs da gökgürültüsünü icat etti."},
    {"intro.5", "On the night of the storm Sevan died, and left no name.", "وفي ليلة العاصفة ماتت سيڤان، ولم تترك اسماً.",
     "Di şeva bahozê de Sevan mir, û navek li pey xwe nehişt.",
     "风暴之夜，塞万死去，没有留下继承人的名字。",
     "Fırtına gecesi Sevan öldü ve geride bir isim bırakmadı."},
    {"intro.6", "Six banners rose, and each one said: the throne is mine.", "فارتفعت ست رايات، وكل واحدة تقول: العرش لي.",
     "Şeş al bilind bûn, û her yekê got: text ê min e.",
     "六面旗帜升起，每一面都说：王座属于我。",
     "Altı sancak yükseldi ve her biri şöyle dedi: Taht benim."},
    {"intro.7", "The Legion was three hundred strong. Only one remained.", "كان الفيلق ثلاثمئة، ولم يبق منهم إلا واحد.",
     "Lejyona Cemrê sê sed bû, û tenê yek mabû.",
     "余烬军团本有三百人，如今只剩一个。",
     "Kor Lejyonu üç yüz kişiydi; geriye yalnızca biri kaldı."},
    {"intro.8", "He had no army, no gold, and no heir. He had a banner.", "لم يكن له جيش ولا ذهب ولا وريث. كان له راية.",
     "Ne artêş hebû, ne zêr, ne jî mirasgir. Ala wî hebû.",
     "他没有军队，没有黄金，也没有继承人。他只有一面旗。",
     "Ne ordusu vardı, ne altını, ne de varisi. Bir sancağı vardı."},
  };
  for (auto& e : t) { s.set(e.k, Lang::En, e.en); s.set(e.k, Lang::Ar, e.ar); s.set(e.k, Lang::Kmr, e.kmr); s.set(e.k, Lang::Zh, e.zh); s.set(e.k, Lang::Tr, e.tr); }
}
}
