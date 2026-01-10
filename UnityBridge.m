#import <Foundation/Foundation.h>
#import "XperienceLifeIOS-Swift.h"  // change XperienceLifeIOS to your app's module name

// This is what Unity will call via [DllImport("__Internal")]
void HideUnityFromNative(void) {
    dispatch_async(dispatch_get_main_queue(), ^{
        [UnityManagerSwiftWrapper hideUnity];
    });
}
