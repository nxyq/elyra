#import <Foundation/Foundation.h>
@interface ZsignBridge : NSObject
+ (BOOL)signAppAtPath:(NSString *)appPath p12:(NSString *)p12Path prov:(NSString *)provPath
              password:(NSString *)password bundleID:(NSString *)bundleID error:(NSError **)error;
@end
