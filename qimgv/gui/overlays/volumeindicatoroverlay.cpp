#include "volumeindicatoroverlay.h"
#include <QStyle>

VolumeIndicatorOverlay::VolumeIndicatorOverlay(FloatingWidgetContainer *parent)
    : OverlayWidget(parent),
      minusButton("-"),
      plusButton("+"),
      hideDelay(1500)
{
    visibilityTimer.setSingleShot(true);

    for(QPushButton *btn : {&minusButton, &plusButton}) {
        btn->setObjectName("volumeButton");
        btn->setFixedSize(22, 22);
        btn->setFocusPolicy(Qt::NoFocus);
        btn->setCursor(Qt::ArrowCursor);
        btn->setAutoRepeat(true);
        btn->setAutoRepeatDelay(400);
        btn->setAutoRepeatInterval(80);
    }

    bar.setRange(0, MAX_VOLUME);
    bar.setTextVisible(false);
    bar.setFixedSize(150, 6);

    label.setAlignment(Qt::AlignRight | Qt::AlignVCenter);
    label.setFixedWidth(QFontMetrics(QApplication::font()).horizontalAdvance("150%") + 4);

    layout.setContentsMargins(10, 6, 12, 6);
    layout.setSpacing(8);
    layout.addWidget(&minusButton, 0, Qt::AlignVCenter);
    layout.addWidget(&bar, 0, Qt::AlignVCenter);
    layout.addWidget(&plusButton, 0, Qt::AlignVCenter);
    layout.addWidget(&label);

    this->setLayout(&layout);
    this->setPosition(FloatingWidgetPosition::TOP);
    setHorizontalMargin(0);
    setVerticalMargin(24);

    setFadeEnabled(true);
    setFadeDuration(300);

    connect(&visibilityTimer, &QTimer::timeout, this, &VolumeIndicatorOverlay::hideAnimated);
    connect(&minusButton, &QPushButton::clicked, this, [this]() {
        restartTimer();
        emit volumeDownRequested();
    });
    connect(&plusButton, &QPushButton::clicked, this, [this]() {
        restartTimer();
        emit volumeUpRequested();
    });

    setVolume(100);
    if(parent)
        setContainerSize(parent->size());
}

void VolumeIndicatorOverlay::setVolume(int volume) {
    volume = qBound(0, volume, int(MAX_VOLUME));
    bool boosted = volume > 100;
    bar.setValue(volume);
    label.setText(QString::number(volume) + "%");
    // drives the red "boost" styling in the stylesheet
    if(bar.property("boosted").toBool() != boosted) {
        bar.setProperty("boosted", boosted);
        label.setProperty("boosted", boosted);
        for(QWidget *w : {static_cast<QWidget*>(&bar), static_cast<QWidget*>(&label)}) {
            w->style()->unpolish(w);
            w->style()->polish(w);
        }
    }
    plusButton.setEnabled(volume < MAX_VOLUME);
    minusButton.setEnabled(volume > 0);
    adjustSize();
    recalculateGeometry();
}

void VolumeIndicatorOverlay::recalculateGeometry() {
    OverlayWidget::recalculateGeometry();
}

void VolumeIndicatorOverlay::show() {
    visibilityTimer.stop();
    OverlayWidget::show();
}

// show, then fade out after `duration` ms
// calling it again while visible restarts the timer
void VolumeIndicatorOverlay::show(int duration) {
    hideDelay = duration;
    visibilityTimer.stop();
    OverlayWidget::show();
    if(!underMouse())
        restartTimer();
}

void VolumeIndicatorOverlay::restartTimer() {
    visibilityTimer.start(hideDelay);
}

// stay visible while the mouse is over the control
#if QT_VERSION >= QT_VERSION_CHECK(6, 0, 0)
void VolumeIndicatorOverlay::enterEvent(QEnterEvent *event) {
#else
void VolumeIndicatorOverlay::enterEvent(QEvent *event) {
#endif
    visibilityTimer.stop();
    OverlayWidget::enterEvent(event);
}

void VolumeIndicatorOverlay::leaveEvent(QEvent *event) {
    if(isVisible())
        restartTimer();
    OverlayWidget::leaveEvent(event);
}
