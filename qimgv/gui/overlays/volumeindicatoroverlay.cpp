#include "volumeindicatoroverlay.h"

VolumeIndicatorOverlay::VolumeIndicatorOverlay(FloatingWidgetContainer *parent) : OverlayWidget(parent) {
    visibilityTimer.setSingleShot(true);
    visibilityTimer.setInterval(1500);

    bar.setRange(0, 100);
    bar.setTextVisible(false);
    bar.setFixedSize(120, 6);

    label.setAlignment(Qt::AlignRight | Qt::AlignVCenter);
    label.setFixedWidth(QFontMetrics(QApplication::font()).horizontalAdvance("100%") + 4);

    layout.setContentsMargins(12, 8, 12, 8);
    layout.setSpacing(10);
    layout.addWidget(&bar, 0, Qt::AlignVCenter);
    layout.addWidget(&label);

    this->setLayout(&layout);
    this->setPosition(FloatingWidgetPosition::TOP);
    setHorizontalMargin(0);
    setVerticalMargin(24);

    setFadeEnabled(true);
    setFadeDuration(300);

    connect(&visibilityTimer, &QTimer::timeout, this, &VolumeIndicatorOverlay::hideAnimated);

    setVolume(100);
    if(parent)
        setContainerSize(parent->size());
}

void VolumeIndicatorOverlay::setVolume(int volume) {
    volume = qBound(0, volume, 100);
    bar.setValue(volume);
    label.setText(QString::number(volume) + "%");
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
    visibilityTimer.stop();
    OverlayWidget::show();
    visibilityTimer.setInterval(duration);
    visibilityTimer.start();
}
