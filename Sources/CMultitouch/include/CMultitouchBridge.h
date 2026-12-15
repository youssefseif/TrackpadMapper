// CMultitouchBridge — lettore raw del trackpad via MultitouchSupport (privato).
//
// Derivato da Glide (https://github.com/Vatsal057/Glide, MIT) di Vatsal Garg:
// ponte C verso /System/Library/PrivateFrameworks/MultitouchSupport.framework.
// Apre il device di default con dlopen/dlsym (nessun link diretto: se il
// framework o i simboli mancano su un futuro macOS, riporta indisponibile
// invece di crashare) e inoltra i frame di contatto a Swift.
//
// Differenze rispetto all'originale: prefisso simbolo GLD→TKM invariato per
// semplicità (GLD*), rimosso il logging interno.

#ifndef TRACKPADMAPPER_MULTITOUCH_BRIDGE_H
#define TRACKPADMAPPER_MULTITOUCH_BRIDGE_H

#include <stdbool.h>
#include <stdint.h>

typedef struct {
    int32_t identifier;
    int32_t state;
    float x;
    float y;
    float vx;
    float vy;
    float size;
} GLDTouchPoint;

typedef void (*GLDTFrameCallback)(
    const GLDTouchPoint *points,
    int32_t count,
    double timestamp,
    void *context
);

typedef int32_t GLDTStatus;
enum {
    GLDTStatusAvailable = 0,
    GLDTStatusInvalidCallback = 1,
    GLDTStatusFrameworkUnavailable = 2,
    GLDTStatusRequiredSymbolsUnavailable = 3,
    GLDTStatusDefaultDeviceUnavailable = 4,
    GLDTStatusStartFailed = 5
};

GLDTStatus GLDTGetAvailabilityStatus(void);
GLDTStatus GLDTGetLastStartStatus(void);
bool GLDTIsAvailable(void);

// True se il device sta ancora fornendo frame (falso dopo sleep/wake: va ricostruito).
bool GLDTIsDeviceRunning(void);
bool GLDTStart(GLDTFrameCallback callback, void *context);
void GLDTStop(void);

// Minimo numero di contatti simultanei per inoltrare un frame a Swift (default 3).
void GLDTSetMinimumContactCount(int32_t count);

// Dimensioni fisiche del sensore in millimetri (per gli edge slider reali).
bool GLDTGetSurfaceDimensions(double *width_mm, double *height_mm);

#endif
