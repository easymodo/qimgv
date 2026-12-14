#pragma once

#include "gui/overlays/volumeindicatoroverlay.h"

struct VolumeIndicatorOverlayStateBuffer {
    int volume = 100;
};

// Creates the overlay lazily, on first use.
class VolumeIndicatorOverlayProxy {
public:
    explicit VolumeIndicatorOverlayProxy(FloatingWidgetContainer *parent = nullptr);
    ~VolumeIndicatorOverlayProxy();
    void init();
    void show();
    void show(int duration);
    void hide();
    void setVolume(int volume);

private:
    FloatingWidgetContainer *container;
    VolumeIndicatorOverlay *overlay;
    VolumeIndicatorOverlayStateBuffer stateBuf;
};
