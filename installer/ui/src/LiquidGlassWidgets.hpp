#pragma once
#include <QPointF>
#include <QPushButton>
#include <QStackedWidget>
#include <QTimer>
#include <QWidget>

// Векторные иконки, рисуются кодом через QPainter.
enum class GlassIcon {
    Logo, Nvme, Sata, Usb, Shield, Gear, Check, Power, Restart, Globe, Keyboard, Disk, Warning, Error, Auto, Manual, Live, Arrow
};
void drawGlassIcon(QPainter &p, GlassIcon icon, const QRectF &r, const QColor &color, qreal progress = 1.0);

// Плавно показать или спрятать элемент (вместо резкого setVisible)
void fadeWidget(QWidget *w, bool on, int ms = 260);

// Фон на весь экран: спокойный тёмный градиент (минимализм, без анимированных пятен).
class GlassBackground : public QWidget {
    Q_OBJECT
public:
    explicit GlassBackground(QWidget *parent = nullptr);
protected:
    void paintEvent(QPaintEvent *) override;
};

// Стеклянная карточка: rgba(24,28,38,215), обводка rgba(255,255,255,45), радиус 20, блик сверху.
class GlassPanel : public QWidget {
    Q_OBJECT
public:
    explicit GlassPanel(QWidget *parent = nullptr, qreal radius = 20.0);
    void setRadius(qreal r) { m_radius = r; update(); }
protected:
    void paintEvent(QPaintEvent *) override;
private:
    qreal m_radius;
};

// Кнопка в стиле Liquid Glass с анимацией наведения. Вид: Primary / Secondary / Danger / Round.
class GlassButton : public QPushButton {
    Q_OBJECT
    Q_PROPERTY(qreal hoverLevel READ hoverLevel WRITE setHoverLevel)
public:
    enum Kind { Primary, Secondary, Danger, Round };
    explicit GlassButton(const QString &text = QString(), Kind kind = Secondary, QWidget *parent = nullptr);
    void setIcon(GlassIcon icon) { m_icon = icon; m_hasIcon = true; update(); }
    void setIconFlip(bool f) { m_flip = f; update(); }    // зеркально по горизонтали (стрелка «назад»)
    qreal hoverLevel() const { return m_hover; }
    void setHoverLevel(qreal v) { m_hover = v; update(); }
    QSize sizeHint() const override;
protected:
    void paintEvent(QPaintEvent *) override;
    void enterEvent(QEnterEvent *) override;
    void leaveEvent(QEvent *) override;
    void mousePressEvent(QMouseEvent *) override;
    void mouseMoveEvent(QMouseEvent *) override;
    void mouseReleaseEvent(QMouseEvent *) override;
private:
    void spring();
    QTimer m_spring;                // пружина: кнопка прижимается, тянется за курсором и колышется после отпускания
    QPointF m_pull, m_pullV, m_aim;
    qreal m_p = 1, m_pV = 0, m_pAim = 1;
    Kind m_kind;
    GlassIcon m_icon = GlassIcon::Arrow;
    bool m_hasIcon = false;
    bool m_flip = false;
    qreal m_hover = 0.0;
};

// Анимированный прогресс-бар с бегущим бликом.
class GlassProgressBar : public QWidget {
    Q_OBJECT
    Q_PROPERTY(qreal shown READ shown WRITE setShown)
public:
    explicit GlassProgressBar(QWidget *parent = nullptr);
    void setValue(int v);       // 0..100
    int value() const { return m_value; }
    qreal shown() const { return m_shown; }
    void setShown(qreal v) { m_shown = v; update(); }
    QSize sizeHint() const override { return {400, 18}; }
protected:
    void paintEvent(QPaintEvent *) override;
private:
    int m_value = 0;
    qreal m_shown = 0.0;
    qreal m_shine = 0.0;
    QTimer m_timer;
};

// Переключатель с анимацией.
class GlassSwitch : public QWidget {
    Q_OBJECT
    Q_PROPERTY(qreal knob READ knob WRITE setKnob)
public:
    explicit GlassSwitch(QWidget *parent = nullptr);
    bool isChecked() const { return m_checked; }
    void setChecked(bool c, bool animate = true);
    qreal knob() const { return m_knob; }
    void setKnob(qreal v) { m_knob = v; update(); }
    QSize sizeHint() const override { return {54, 30}; }
signals:
    void toggled(bool checked);
protected:
    void paintEvent(QPaintEvent *) override;
    void mouseReleaseEvent(QMouseEvent *) override;
private:
    bool m_checked = false;
    qreal m_knob = 0.0;
};

// Карточка выбора (автоматическая / выборочная установка, диски).
class ChoiceCard : public QWidget {
    Q_OBJECT
    Q_PROPERTY(qreal glow READ glow WRITE setGlow)
public:
    explicit ChoiceCard(GlassIcon icon, QWidget *parent = nullptr);
    void setTexts(const QString &title, const QString &subtitle, const QString &badge = QString());
    void setSelected(bool s);
    bool isSelected() const { return m_selected; }
    qreal glow() const { return m_glow; }
    void setGlow(qreal g) { m_glow = g; update(); }
    void setIcon(GlassIcon icon) { m_icon = icon; update(); }
signals:
    void clicked();
protected:
    void paintEvent(QPaintEvent *) override;
    void mouseReleaseEvent(QMouseEvent *) override;
    void enterEvent(QEnterEvent *) override;
    void leaveEvent(QEvent *) override;
private:
    GlassIcon m_icon;
    QString m_title, m_subtitle, m_badge;
    bool m_selected = false, m_hovered = false;
    qreal m_glow = 0.0;
};

// Холст с одной иконкой (в том числе анимированная галочка завершения).
class IconCanvas : public QWidget {
    Q_OBJECT
    Q_PROPERTY(qreal progress READ progress WRITE setProgress)
public:
    explicit IconCanvas(GlassIcon icon, const QColor &color = Qt::white, QWidget *parent = nullptr);
    void setIcon(GlassIcon icon, const QColor &color) { m_icon = icon; m_color = color; update(); }
    qreal progress() const { return m_progress; }
    void setProgress(qreal p) { m_progress = p; update(); }
    void animateIn();
protected:
    void paintEvent(QPaintEvent *) override;
private:
    GlassIcon m_icon;
    QColor m_color;
    qreal m_progress = 1.0;
};

// QStackedWidget с плавным перетеканием прозрачности и сдвигом при смене страниц.
class FadeStack : public QStackedWidget {
    Q_OBJECT
public:
    explicit FadeStack(QWidget *parent = nullptr);
    void fadeTo(int index, int direction = 1);   // direction: +1 вперёд, -1 назад
private:
    bool m_busy = false;
};
