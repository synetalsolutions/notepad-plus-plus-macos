// Bridging header for the SwiftUI app: exposes the ObjC++ engine (NppConfig,
// NppEditor, NppDocument) and plugin SDK without dragging C++ headers into Swift.
#import <Cocoa/Cocoa.h>
#import "NppSciConstants.h"
#import "NppConfig.h"
#import "NppDocument.h"
#import "NppEditor.h"
#import "NppMacPluginAPI.h"
