// Public Objective-C API declarations used by the standalone device build.
typedef _Bool BOOL;
typedef unsigned long UInt;
typedef long Int;
typedef struct { double x,y; } Point;
typedef struct { double w,h; } Size;
typedef struct { Point origin; Size size; } Rect;
typedef struct { double top,left,bottom,right; } Insets;
typedef struct { double latitude,longitude; } Coordinate;
typedef struct { Coordinate center; struct {double lat,lon;} span; } Region;
#define box(x,y,w,h) ((Rect){{x,y},{w,h}})
#define nil ((id)0)
#define YES ((BOOL)1)
#define NO ((BOOL)0)
__attribute__((objc_root_class))
@interface NSObject
+(instancetype)alloc;
+(instancetype)new;
+(Class)class;
-(instancetype)init;
-(BOOL)isEqual:(id)obj;
@end
@interface NSCharacterSet:NSObject
+(instancetype)whitespaceAndNewlineCharacterSet;
+(instancetype)alphanumericCharacterSet;
@end
@interface NSString:NSObject
@property(readonly) UInt length;
@property(readonly) NSString *lowercaseString;
+(instancetype)stringWithFormat:(NSString*)f,...;
-(instancetype)stringByTrimmingCharactersInSet:(NSCharacterSet*)set;
-(instancetype)stringByAddingPercentEncodingWithAllowedCharacters:(NSCharacterSet*)set;
-(instancetype)stringByAppendingString:(NSString*)s;
-(BOOL)containsString:(NSString*)s;
-(BOOL)hasPrefix:(NSString*)s;
-(BOOL)hasSuffix:(NSString*)s;
@end
extern NSString *NSStringFromClass(Class);
@interface NSArray:NSObject
+(instancetype)arrayWithObjects:(const id[])objects count:(UInt)n;
-(id)objectAtIndexedSubscript:(UInt)n;
@property(readonly) id firstObject,lastObject;
@property(readonly) UInt count;
@end
@interface NSDictionary:NSObject
+(instancetype)dictionaryWithObjects:(const id[])o forKeys:(const id[])k count:(UInt)n;
@end
@interface NSDate:NSObject
@property(readonly) double timeIntervalSinceNow,timeIntervalSince1970;
@end
@interface NSURL:NSObject
+(instancetype)URLWithString:(NSString*)s;
@property(readonly) NSString *scheme,*host,*user,*password,*absoluteString,*lastPathComponent;
@end
@interface NSURLRequest:NSObject
+(instancetype)requestWithURL:(NSURL*)url;
@property(readonly) NSURL *URL;
@end
@interface NSOperationQueue:NSObject
+(instancetype)mainQueue;
@end
@interface NSTimer:NSObject
+(instancetype)scheduledTimerWithTimeInterval:(double)sec target:(id)o selector:(SEL)sel userInfo:(id)info repeats:(BOOL)rep;
@end
@interface UIColor:NSObject
+(instancetype)colorWithRed:(double)r green:(double)g blue:(double)b alpha:(double)a;
+(instancetype)whiteColor;
+(instancetype)clearColor;
@end
@interface UIFont:NSObject
+(instancetype)systemFontOfSize:(double)size weight:(double)weight;
@end
@interface UIImage:NSObject
+(instancetype)systemImageNamed:(NSString*)name;
+(instancetype)imageNamed:(NSString*)name;
@end
@interface CALayer:NSObject
@property double cornerRadius;
@end
@interface UIResponder:NSObject
-(BOOL)resignFirstResponder;
-(BOOL)becomeFirstResponder;
@end
@interface UIView:UIResponder
-(instancetype)initWithFrame:(Rect)r;
@property Rect frame,bounds;
@property(readonly) Insets safeAreaInsets;
@property BOOL hidden,clipsToBounds;
@property Int overrideUserInterfaceStyle,contentMode;
@property(strong) UIColor *backgroundColor,*tintColor;
@property(readonly) CALayer *layer;
-(void)addSubview:(UIView*)v;
-(void)bringSubviewToFront:(UIView*)v;
-(void)setNeedsLayout;
-(BOOL)endEditing:(BOOL)force;
-(void)removeFromSuperview;
@end
@interface UIViewController:UIResponder
@property(strong) UIView *view;
@property(readonly) UIViewController *presentedViewController;
-(void)viewDidLoad;
-(void)viewDidLayoutSubviews;
-(void)presentViewController:(UIViewController*)c animated:(BOOL)a completion:(void(^)(void))completion;
-(void)dismissViewControllerAnimated:(BOOL)a completion:(void(^)(void))completion;
@end
@interface UIWindowScene:NSObject
@end
@interface UIWindow:UIView
-(instancetype)initWithWindowScene:(UIWindowScene*)scene;
@property(strong) UIViewController *rootViewController;
-(void)makeKeyAndVisible;
@end
@interface UIApplication:UIResponder
+(instancetype)sharedApplication;
-(void)openURL:(NSURL*)url options:(NSDictionary*)opts completionHandler:(void(^)(BOOL))cb;
@end
extern int UIApplicationMain(int argc,char**argv,NSString*principal,NSString*delegate);
@interface UILabel:UIView
@property(copy) NSString *text;
@property(strong) UIColor *textColor;
@property(strong) UIFont *font;
@property Int textAlignment,numberOfLines;
@property BOOL adjustsFontSizeToFitWidth;
@property double minimumScaleFactor;
@end
@interface UIControl:UIView
@property BOOL enabled;
@property Int tag;
-(void)addTarget:(id)target action:(SEL)a forControlEvents:(UInt)events;
@end
@interface UIButton:UIControl
+(instancetype)buttonWithType:(Int)t;
@property(readonly) UILabel *titleLabel;
-(void)setImage:(UIImage*)i forState:(UInt)state;
-(void)setTitle:(NSString*)title forState:(UInt)state;
-(void)setTitleColor:(UIColor*)c forState:(UInt)state;
@end
@interface UITextField:UIControl
@property(weak) id delegate;
@property(copy) NSString *text,*placeholder;
@property Int keyboardType,returnKeyType,autocapitalizationType,autocorrectionType,clearButtonMode,borderStyle;
@property(strong) UIFont *font;
-(void)selectAll:(id)sender;
@end
@interface UIImageView:UIView
-(instancetype)initWithImage:(UIImage*)i;
@end
@interface CLLocation:NSObject
@property(readonly) Coordinate coordinate;
@property(readonly) double speed,horizontalAccuracy;
@property(readonly) NSDate *timestamp;
@end
@interface CLLocationManager:NSObject
@property(weak) id delegate;
@property double desiredAccuracy;
@property(readonly) int authorizationStatus;
-(void)startUpdatingLocation;
-(void)stopUpdatingLocation;
-(void)requestWhenInUseAuthorization;
@end
@interface CMMotionActivity:NSObject
@property(readonly) BOOL stationary,automotive;
@property(readonly) Int confidence;
@end
@interface CMMotionActivityManager:NSObject
+(BOOL)isActivityAvailable;
+(Int)authorizationStatus;
-(void)startActivityUpdatesToQueue:(NSOperationQueue*)q withHandler:(void(^)(CMMotionActivity*))handler;
-(void)stopActivityUpdates;
@end
@interface MKMapView:UIView
@property BOOL showsUserLocation;
@property Region region;
-(void)setRegion:(Region)region animated:(BOOL)animated;
-(void)addAnnotation:(id)a;
-(void)removeAnnotation:(id)a;
@end
@interface MKPointAnnotation:NSObject
@property Coordinate coordinate;
@property(copy) NSString *title;
@end
@interface MKLocalSearchRequest:NSObject
@property(copy) NSString *naturalLanguageQuery;
@property Region region;
@end
@interface MKPlacemark:NSObject
@property(readonly) Coordinate coordinate;
@end
@interface MKMapItem:NSObject
@property(readonly) MKPlacemark *placemark;
@property(readonly) NSString *name;
-(BOOL)openInMapsWithLaunchOptions:(NSDictionary*)options;
@end
@interface MKLocalSearchResponse:NSObject
@property(readonly) NSArray *mapItems;
@end
@interface MKLocalSearch:NSObject
-(instancetype)initWithRequest:(MKLocalSearchRequest*)request;
-(void)startWithCompletionHandler:(void(^)(MKLocalSearchResponse*,id))cb;
-(void)cancel;
@end
@interface WKWebViewConfiguration:NSObject
@property BOOL allowsInlineMediaPlayback;
@end
@interface WKFrameInfo:NSObject
@property(readonly,getter=isMainFrame) BOOL mainFrame;
@end
@interface WKNavigationAction:NSObject
@property(readonly) NSURLRequest *request;
@property(readonly) WKFrameInfo *targetFrame;
@end
@interface WKWebView:UIView
-(instancetype)initWithFrame:(Rect)r configuration:(WKWebViewConfiguration*)conf;
@property(weak) id navigationDelegate;
@property BOOL allowsBackForwardNavigationGestures;
@property(readonly) NSURL *URL;
@property(readonly) BOOL canGoBack;
-(id)loadRequest:(NSURLRequest*)req;
-(id)reload;
-(id)goBack;
-(void)stopLoading;
-(void)pauseAllMediaPlaybackWithCompletionHandler:(void(^)(void))cb;
@end
@interface AVAudioSessionPortDescription:NSObject
@property(readonly) NSString *portType;
@end
@interface AVAudioSessionRouteDescription:NSObject
@property(readonly) NSArray *outputs;
@end
@interface AVAudioSession:NSObject
+(instancetype)sharedInstance;
@property(readonly) AVAudioSessionRouteDescription *currentRoute;
@end
extern NSString * const AVAudioSessionPortCarAudio;
@interface UTType:NSObject
@end
extern UTType * const UTTypeAudio;
@interface UIDocumentPickerViewController:UIViewController
-(instancetype)initForOpeningContentTypes:(NSArray*)types asCopy:(BOOL)copy;
@property(weak) id delegate;
@end
@interface AVAudioPlayer:NSObject
-(instancetype)initWithContentsOfURL:(NSURL*)url error:(id*)err;
@property(readonly,getter=isPlaying) BOOL playing;
@property double currentTime;
@property(readonly) double duration;
-(BOOL)play;
-(void)pause;
@end
extern NSString * const MKLaunchOptionsDirectionsModeKey;
extern NSString * const MKLaunchOptionsDirectionsModeDriving;
@protocol UIApplicationDelegate @end
@protocol UIWindowSceneDelegate @end
@protocol UITextFieldDelegate @end
@protocol CLLocationManagerDelegate @end
@protocol UIDocumentPickerDelegate @end
@protocol WKNavigationDelegate @end
@interface UIView(Accessibility)
@property(copy) NSString *accessibilityLabel;
@end
@interface UITextField(Editing)
@property(readonly,getter=isEditing) BOOL editing;
@end
