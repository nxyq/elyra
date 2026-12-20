// Bridge to zhlynn/zsign (MIT). Targets the ZSignAsset / ZBundle API.
// If setup.sh warned that this API is missing, adapt the two calls below to your zsign version.
#import "ZsignBridge.h"
#include "common/common.h"
#include "openssl.h"
#include "macho.h"
#include "bundle.h"

@implementation ZsignBridge
+ (BOOL)signAppAtPath:(NSString *)appPath p12:(NSString *)p12Path prov:(NSString *)provPath
              password:(NSString *)password bundleID:(NSString *)bundleID error:(NSError **)error {
    auto fail = ^BOOL(NSString *msg) {
        if (error) *error = [NSError errorWithDomain:@"Elyra" code:1 userInfo:@{NSLocalizedDescriptionKey: msg}];
        return NO;
    };
    ZSignAsset zsa;
    // The .p12 is passed as the private-key file; zsign reads the cert from it using the password.
    if (!zsa.Init("", p12Path.UTF8String, provPath.UTF8String, "", password.UTF8String)) {
        return fail(@"Could not load certificate/profile. Check the password and that the profile matches the certificate.");
    }
    ZBundle bundle;
    bool ok = bundle.SignFolder(&zsa, appPath.UTF8String, bundleID.UTF8String, "", "", {}, true, false, false);
    return ok ? YES : fail(@"zsign failed to sign the app.");
}
@end
