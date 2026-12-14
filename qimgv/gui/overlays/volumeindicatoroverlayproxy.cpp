#include "volumeindicatoroverlayproxy.h"

VolumeIndicatorOverlayProxy::VolumeIndicatorOverlayProxy(FloatingWidgetContainer *parent)
    : QObject(parent),
      container(parent),
      overlay(nullptr)
{
}

VolumeIndicatorOverlayProxy::~VolumeIndicatorOverlayProxy() {
    if(overlay)
        overlay->deleteLater();
}

void VolumeIndicatorOverlayProxy::show() {
    init();
    overlay->show();
}

void VolumeIndicatorOverlayProxy::show(int duration) {
    init();
    overlay->show(duration);
}

void VolumeIndicatorOverlayProxy::hide() {
    if(overlay)
        overlay->hide();
}

void VolumeIndicatorOverlayProxy::setVolume(int volume) {
    if(overlay)
        overlay->setVolume(volume);
    else
        stateBuf.volume = volume;
}

void VolumeIndicatorOverlayProxy::init() {
    if(overlay)
        return;
    overlay = new VolumeIndicatorOverlay(container);
    overlay->setVolume(stateBuf.volume);
    connect(overlay, &VolumeIndicatorOverlay::volumeUpRequested,   this, &VolumeIndicatorOverlayProxy::volumeUpRequested);
    connect(overlay, &VolumeIndicatorOverlay::volumeDownRequested, this, &VolumeIndicatorOverlayProxy::volumeDownRequested);
}
