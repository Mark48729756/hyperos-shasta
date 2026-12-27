#pragma once
#include <QElapsedTimer>
#include <QImage>
#include <QPixmap>
#include <QTimer>
#include <QWidget>
#include <functional>
#include <vector>

// Обои на весь экран: одни и те же у приветствия и установщика. blurred = сильно размытые (для стеклянных карточек).
const QImage &helloWallpaper(const QSize &size, bool blurred = false);

// Приветствие: начинается с кадра заставки (чёрный фон, логотип на том же месте), логотип закручивается в каплю
// жидкого стекла, капля пишет слово рукописной линией поверх обоев, дальше слова на разных языках сменяют друг друга.
class HelloView : public QWidget
{
public:
    explicit HelloView(const QString &lang, bool once, QWidget *parent = nullptr);
    std::function<void()> onFirst;                     // первое слово написано
    std::function<void(int)> onWord;                   // началось слово с этим номером
    std::function<void()> onEnd;                       // (once) показ закончен
    void skipIntro();

protected:
    void paintEvent(QPaintEvent *) override;
    void resizeEvent(QResizeEvent *) override;

private:
    enum Phase { Splash, Morph, Write, Hold, Melt };
    struct Pt { float x, y; };
    void layoutWord(int index);
    void tick();
    void stamp(const Pt &a, const Pt &b);
    void extendTo(float len);
    void shade();
    void enter(Phase p);
    Pt morphPoint() const;

    int m_word = 0;
    bool m_once, m_firstDone = false, m_seen = false, m_live = false, m_wasWhole = true;
    Phase m_phase = Splash;
    QElapsedTimer m_clock, m_life;
    QTimer m_timer;
    QPixmap m_logo;
    QRect m_area;                                      // где рисуется стекло
    std::vector<std::vector<Pt>> m_strokes;            // в пикселях области
    float m_total = 0, m_done = 0, m_radius = 12, m_tube = 12, m_drop = 0, m_black = 1;
    size_t m_si = 0, m_pi = 0;                         // где сейчас перо
    float m_segDone = 0;
    Pt m_tip{0, 0}, m_logoAt{0, 0};
    float m_morph = 0;
    std::vector<float> m_dist, m_field;                // расстояние до линии пера; готовая форма
    QRect m_box, m_shown;                              // занятая часть области
    QImage m_glass;
};