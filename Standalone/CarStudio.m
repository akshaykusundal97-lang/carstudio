#import "Platform.h"

static UIColor *color(unsigned rgb) {
  return [UIColor colorWithRed:(rgb>>16)/255.0 green:((rgb>>8)&255)/255.0 blue:(rgb&255)/255.0 alpha:1];
}
static double max(double a,double b){return a>b?a:b;}
static double min(double a,double b){return a<b?a:b;}
static Region region(Coordinate center,double span) {return (Region){center,{span,span}};}
static UIView *surface(UIView *parent,unsigned rgb,double radius) {
  UIView *v=[UIView new]; v.backgroundColor=color(rgb); v.clipsToBounds=YES; v.layer.cornerRadius=radius;
  [parent addSubview:v]; return v;
}
static UILabel *label(UIView *v,NSString *s,double size,unsigned rgb) {
  UILabel *l=[UILabel new]; l.text=s; l.textColor=color(rgb); l.font=[UIFont systemFontOfSize:size weight:0.45];
  l.adjustsFontSizeToFitWidth=YES; l.minimumScaleFactor=0.72; [v addSubview:l]; return l;
}
static UIButton *button(UIView *v,id controller,SEL action,NSString *symbol,NSString *title) {
  UIButton *b=[UIButton buttonWithType:1]; b.layer.cornerRadius=12; b.tintColor=color(0x80e4fb);
  b.titleLabel.font=[UIFont systemFontOfSize:14 weight:0.4];
  if(symbol) [b setImage:[UIImage systemImageNamed:symbol] forState:0];
  [b setTitle:title forState:0]; [b addTarget:controller action:action forControlEvents:64]; [v addSubview:b]; return b;
}
static UITextField *field(UIView *v,id controller,NSString *prompt) {
  UITextField *f=[UITextField new]; f.placeholder=prompt; f.delegate=controller; f.borderStyle=3;
  f.returnKeyType=6; f.autocapitalizationType=0; f.autocorrectionType=1; f.clearButtonMode=1;
  f.font=[UIFont systemFontOfSize:15 weight:0]; [v addSubview:f];return f;
}
static WKWebView *browser(UIView *v,id controller) {
  WKWebViewConfiguration *c=[WKWebViewConfiguration new]; c.allowsInlineMediaPlayback=YES;
  WKWebView *w=[[WKWebView alloc] initWithFrame:box(0,0,1,1) configuration:c];
  w.navigationDelegate=controller; w.allowsBackForwardNavigationGestures=YES; [v addSubview:w]; return w;
}
static void load(WKWebView *web,NSString *address) {
  NSURL *url=[NSURL URLWithString:address];
  if(url.host.length && [url.scheme.lowercaseString isEqual:@"https"]&&!url.user&&!url.password)
    [web loadRequest:[NSURLRequest requestWithURL:url]];
}
@interface Dashboard:UIViewController <UITextFieldDelegate,CLLocationManagerDelegate,UIDocumentPickerDelegate,WKNavigationDelegate> {
  UIView *cards[3], *gate;
  UIButton *zoom[3],*locate,*openMaps,*toggle,*back,*youtube,*files,*play,*music,*accept;
  UILabel *brand,*status,*hint,*state,*track,*message;
  UIImageView *mark;
  UITextField *destination,*address;
  WKWebView *web,*media;
  AVAudioPlayer *player;
  MKMapView *map;
  MKLocalSearch *search;
  MKPointAnnotation *pin;
  MKMapItem *place;
  CLLocationManager *gps;
  CLLocation *last;
  CMMotionActivityManager *motion;
  BOOL active,still,parked,checking,centered;
  double since;
  Int focus,restore;
}
-(void)foreground:(BOOL)value;
@end
@implementation Dashboard
-(void)viewDidLoad {
  [super viewDidLoad];
  UIView *root=self.view; root.backgroundColor=color(0x080e18); root.overrideUserInterfaceStyle=2;
  root.tintColor=color(0x72e1fb);
  mark=[[UIImageView alloc] initWithImage:[UIImage imageNamed:@"Mark"]];mark.layer.cornerRadius=9;
  mark.clipsToBounds=YES; [root addSubview:mark];
  brand=label(root,@"Car Studio",20,0xf8fbff);
  status=label(root,@"",13,0x99b2ca);status.textAlignment=2;
  toggle=button(root,self,@selector(switchMode),nil,@"Parked?"); toggle.backgroundColor=color(0x16394d);
  for(Int i=0;i<3;i++){
    cards[i]=surface(root,0x152233,19);
    zoom[i]=button(cards[i],self,@selector(enlarge:),@"arrow.up.left.and.arrow.down.right",nil);zoom[i].tag=i+1;
  }
  destination=field(cards[0],self,@"Where to?");
  locate=button(cards[0],self,@selector(locate),@"location.fill",nil);
  openMaps=button(cards[0],self,@selector(directions),@"arrow.triangle.turn.up.right.diamond.fill",nil);
  map=[MKMapView new]; map.region=region((Coordinate){18.5204,73.8567},0.084); [cards[0] addSubview:map];
  back=button(cards[1],self,@selector(previous),@"chevron.backward",nil);
  address=field(cards[1],self,@"Search or enter URL"); address.keyboardType=10;
  youtube=button(cards[2],self,@selector(showYouTube),@"play.rectangle.fill",nil); youtube.tintColor=color(0xff7182);
  music=button(cards[2],self,@selector(showMusic),@"music.note",nil);
  files=button(cards[2],self,@selector(chooseAudio),@"folder",nil);
  play=button(cards[2],self,@selector(playPause),@"play.fill",nil);
  locate.accessibilityLabel=@"My location";openMaps.accessibilityLabel=@"Directions in Maps";
  back.accessibilityLabel=@"Back or reload";youtube.accessibilityLabel=@"YouTube";
  music.accessibilityLabel=@"YouTube Music";files.accessibilityLabel=@"Choose audio file";
  play.accessibilityLabel=@"Play or pause audio";
  zoom[0].accessibilityLabel=@"Toggle full map";zoom[1].accessibilityLabel=@"Toggle full browser";
  zoom[2].accessibilityLabel=@"Toggle full player";
  track=label(cards[2],@"Open an audio file",15,0xe8f5ff);track.textAlignment=1;
  gate=surface(root,0x142335,18);
  state=label(gate,@"Parked mode",17,0xeff7ff);
  hint=label(gate,@"",14,0xbcd0e3);hint.numberOfLines=3;
  accept=button(gate,self,@selector(confirm),nil,@"I'm parked");accept.backgroundColor=color(0x214761);
  message=label(root,@"",13,0x9ab5cc);message.textAlignment=1;
  gps=[CLLocationManager new];gps.desiredAccuracy=-1;gps.delegate=self;motion=[CMMotionActivityManager new];
  [NSTimer scheduledTimerWithTimeInterval:1 target:self selector:@selector(update:) userInfo:nil repeats:YES];
  [self update:nil];
}
-(void)viewDidLayoutSubviews {
  [super viewDidLayoutSubviews];
  Insets a=self.view.safeAreaInsets; double x=a.left+10,y=a.top+4;
  double w=self.view.bounds.size.w-x-10-a.right,h=self.view.bounds.size.h-y-a.bottom-6;
  mark.frame=box(x,y+5,32,32);brand.frame=box(x+40,y,110,42);
  toggle.frame=box(x+w-96,y,96,42);
  status.frame=box(x+148,y,max(0,w-255),42);
  y+=50;h=max(100,h-50);
  BOOL wide=w>h;
  for(Int i=0;i<3;i++){
    cards[i].hidden=focus?focus!=i+1:(!parked&&i!=0);
    if(focus) cards[i].frame=box(x,y,w,h);
    [zoom[i] setImage:[UIImage systemImageNamed:focus?@"arrow.down.right.and.arrow.up.left":@"arrow.up.left.and.arrow.down.right"] forState:0];
  }
  gate.hidden=parked||focus; message.hidden=!parked||focus;
  zoom[0].enabled=parked;
  if(!focus && !parked){
    double gh=min(128,h*0.5),gw=min(300,w*0.40);
    cards[0].frame=wide?box(x,y,w-gw-8,h):box(x,y,w,h-gh-8);
    gate.frame=wide?box(x+w-gw,y,gw,h):box(x,y+h-gh,w,gh);
    gw=gate.bounds.size.w;gh=gate.bounds.size.h;
    state.frame=box(15,8,gw-30,24);hint.frame=box(15,32,gw-30,gh-82);
    accept.frame=box(12,gh-47,gw-24,40);
  } else if(!focus){
    message.frame=box(x,y+h-22,w,22); h-=24;
    if(wide){
      double col=(w-16)/3;
      for(Int i=0;i<3;i++) cards[i].frame=box(x+i*(col+8),y,col,h);
    } else {
      double row=(h-16)/3;
      for(Int i=0;i<3;i++) cards[i].frame=box(x,y+i*(row+8),w,row);
    }
  }
  for(Int i=0;i<3;i++){
    double cw=cards[i].bounds.size.w,ch=cards[i].bounds.size.h;
    if(cw<1||ch<1)continue;
    Rect area=box(0,48,cw,max(1,ch-48));zoom[i].frame=box(cw-42,0,42,48);
    if(i==0){
      locate.frame=box(0,0,40,48);destination.frame=box(40,6,max(20,cw-122),36);
      openMaps.frame=box(cw-82,0,40,48);map.frame=area;
    }else if(i==1){
      back.frame=box(0,0,38,48);address.frame=box(38,6,max(20,cw-82),36);web.frame=area;
    }else{
      double step=(cw-42)/4;
      youtube.frame=box(0,0,step,48);music.frame=box(step,0,step,48);
      files.frame=box(2*step,0,step,48);play.frame=box(3*step,0,step,48);
      track.frame=box(10,48,cw-20,max(1,ch-48));media.frame=area;
    }
  }
}
-(void)enlarge:(UIButton*)b {
  [self.view endEditing:YES];focus=focus?0:b.tag;[self.view setNeedsLayout];
}
-(void)foreground:(BOOL)value {
  active=value;
  if(value){[self startSensors];return;}
  [gps stopUpdatingLocation]; [motion stopActivityUpdates]; still=NO; since=0;[self lock];
}
-(void)startSensors {
  if(!active)return;
  if(gps.authorizationStatus>=3){
    map.showsUserLocation=YES; [gps startUpdatingLocation];
    if(checking&&[CMMotionActivityManager isActivityAvailable]){
      __weak Dashboard *owner=self;
      [motion startActivityUpdatesToQueue:[NSOperationQueue mainQueue] withHandler:^(CMMotionActivity *v){
        Dashboard *s=owner;if(!s||!s->active)return;
        s->still=v.stationary&&!v.automotive&&v.confidence>0;[s update:nil];
      }];
    }
  }
}
-(void)locationManagerDidChangeAuthorization:(CLLocationManager*)m { [self startSensors]; }
-(void)locationManager:(CLLocationManager*)m didUpdateLocations:(NSArray*)locations {
  if(!active)return; CLLocation *p=locations.lastObject;
  if(!p)return;
  double t=p.timestamp.timeIntervalSince1970;
  if(t-last.timestamp.timeIntervalSince1970>12||t<last.timestamp.timeIntervalSince1970) since=0;
  last=p;
  if(!centered&&p.horizontalAccuracy>=0&&p.horizontalAccuracy<200){centered=YES;[self locate];}
  if(p.speed<0||p.speed>=0.7||p.horizontalAccuracy<=0||p.horizontalAccuracy>50) since=0;
  else if(!since) since=t;
  [self update:nil];
}
-(void)locationManager:(CLLocationManager*)m didFailWithError:(id)error {since=0;[self lock];}
-(BOOL)eligible {
  NSArray *outputs=[AVAudioSession sharedInstance].currentRoute.outputs;
  for(UInt i=0;i<outputs.count;i++){
    AVAudioSessionPortDescription *port=outputs[i]; if([port.portType isEqual:AVAudioSessionPortCarAudio])return NO;
  }
  return active&&gps.authorizationStatus>=3&&still&&since>0&&last.timestamp.timeIntervalSinceNow>=-12&&
    last.timestamp.timeIntervalSinceNow<=0&&last.timestamp.timeIntervalSince1970-since>=6;
}
-(void)update:(NSTimer*)timer {
  BOOL ready=[self eligible];
  if(parked&&!ready)[self lock];
  status.text=parked?@"Parked":@"Drive";
  if(last&&last.speed>=0&&last.timestamp.timeIntervalSinceNow>-12&&!parked)
    status.text=[NSString stringWithFormat:@"%.0f km/h",last.speed*3.6];
  if(!parked){
    BOOL denied=(gps.authorizationStatus==1||gps.authorizationStatus==2||[CMMotionActivityManager authorizationStatus]==2);
    hint.text=denied?@"Allow Location and Motion & Fitness in Settings.":ready?@"Confirm only when safely parked.":checking?@"Waiting for steady GPS and motion readings. Disconnect CarPlay.":@"Check location and motion to use web and video while parked.";
    accept.enabled=ready||!checking||denied;
    [accept setTitle:denied?@"Open settings":ready?@"I'm safely parked":checking?@"Checking…":@"Check while parked" forState:0];
  }
  [play setImage:[UIImage systemImageNamed:player.playing?@"pause.fill":@"play.fill"] forState:0];
}
-(void)switchMode { if(parked)[self lock];else [self confirm]; }
-(void)confirm {
  if(gps.authorizationStatus==1||gps.authorizationStatus==2||[CMMotionActivityManager authorizationStatus]==2){
    [[UIApplication sharedApplication] openURL:[NSURL URLWithString:@"app-settings:"] options:[NSDictionary new] completionHandler:nil];return;
  }
  if(![self eligible]){
    checking=YES; if(gps.authorizationStatus==0)[gps requestWhenInUseAuthorization];else [self startSensors];
    [self update:nil];return;
  }
  parked=YES;[toggle setTitle:@"Drive" forState:0];
  web=browser(cards[1],self);media=browser(cards[2],self);
  load(web,@"https://duckduckgo.com/");[self showMusic];
  message.text=@"Parked only   •   Tap the arrows to expand any panel";
  [self update:nil];[self.view setNeedsLayout];
}
-(void)lock {
  if(!parked)return;
  [search cancel]; parked=NO; focus=0;restore=0;[self.view endEditing:YES];
  [toggle setTitle:@"Parked?" forState:0];
  [web pauseAllMediaPlaybackWithCompletionHandler:nil];[media pauseAllMediaPlaybackWithCompletionHandler:nil];
  [web stopLoading];[media stopLoading];[web removeFromSuperview];[media removeFromSuperview];web=nil;media=nil;
  [self.view setNeedsLayout];
}
-(void)locate {
  if(gps.authorizationStatus<3){[self confirm];return;}
  if(last)[map setRegion:region(last.coordinate,0.028) animated:YES];
}
-(void)directions {
  if(place&&[place.name isEqual:destination.text])[place openInMapsWithLaunchOptions:@{MKLaunchOptionsDirectionsModeKey:MKLaunchOptionsDirectionsModeDriving}];
  else if(destination.text.length)[self textFieldShouldReturn:destination];
  else [destination becomeFirstResponder];
}
-(void)textFieldDidBeginEditing:(UITextField*)f {
  restore=focus;focus=f==destination?1:2;[self.view setNeedsLayout];[f selectAll:nil];
}
-(void)textFieldDidEndEditing:(UITextField*)f {
  focus=parked?restore:0;[self.view setNeedsLayout];
}
-(BOOL)textFieldShouldReturn:(UITextField*)f {
  NSString *s=[f.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
  [f resignFirstResponder];if(!s.length)return YES;
  if(f==destination){
    [search cancel];place=nil;
    MKLocalSearchRequest *r=[MKLocalSearchRequest new];r.region=map.region;r.naturalLanguageQuery=s;
    search=[[MKLocalSearch alloc] initWithRequest:r];__weak MKLocalSearch *task=search;
    [search startWithCompletionHandler:^(MKLocalSearchResponse *result,id error){
      if(self->search!=task)return;
      self->place=result.mapItems.firstObject;
      if(self->pin)[self->map removeAnnotation:self->pin];
      if(!self->place){self->destination.text=@"";self->destination.placeholder=@"Try another place";return;}
      self->pin=[MKPointAnnotation new];self->pin.coordinate=self->place.placemark.coordinate;
      self->pin.title=self->place.name;self->destination.text=self->place.name;
      [self->map addAnnotation:self->pin];[self->map setRegion:region(self->pin.coordinate,0.018) animated:YES];
    }];
  }else if(parked){
    if([s containsString:@"."]&&![s containsString:@" "]){
      if(![s containsString:@"://"])s=[@"https://" stringByAppendingString:s];
      if(![s.lowercaseString hasPrefix:@"https://"]){message.text=@"Enter an HTTPS address.";return YES;}
      load(web,s);
    }else load(web,[@"https://duckduckgo.com/?q=" stringByAppendingString:[s stringByAddingPercentEncodingWithAllowedCharacters:[NSCharacterSet alphanumericCharacterSet]]]);
  }
  return YES;
}
-(void)webView:(WKWebView*)w decidePolicyForNavigationAction:(WKNavigationAction*)action decisionHandler:(void(^)(Int))decide {
  NSURL *u=action.request.URL;
  BOOL ok=parked&&(([u.scheme.lowercaseString isEqual:@"https"]&&u.host.length&&!u.user&&!u.password)||[u.absoluteString isEqual:@"about:blank"]);
  if(ok&&!action.targetFrame){decide(0);load(w,u.absoluteString);return;}
  decide(ok?1:0);
}
-(void)webView:(WKWebView*)w didFinishNavigation:(id)nav { if(w==web&&!address.editing)address.text=w.URL.absoluteString; }
-(void)webView:(WKWebView*)w didFailProvisionalNavigation:(id)nav withError:(id)error {message.text=@"Page unavailable. Check your connection or try another link.";}
-(void)previous { if(web.canGoBack)[web goBack];else [web reload]; }
-(void)showYouTube { [player pause];media.hidden=NO;load(media,@"https://m.youtube.com/"); }
-(void)showMusic { [player pause];media.hidden=NO;load(media,@"https://music.youtube.com/"); }
-(void)chooseAudio {
  UIDocumentPickerViewController *p=[[UIDocumentPickerViewController alloc] initForOpeningContentTypes:@[UTTypeAudio] asCopy:YES];
  p.delegate=self;[self presentViewController:p animated:YES completion:nil];
}
-(void)documentPicker:(id)picker didPickDocumentsAtURLs:(NSArray*)urls {
  NSURL *u=urls.firstObject;if(!u)return;
  [player pause];player=[[AVAudioPlayer alloc] initWithContentsOfURL:u error:0];
  track.text=player?u.lastPathComponent:@"Unsupported audio file";
  if(player)[self playPause];
}
-(void)playPause {
  if(!player){[self chooseAudio];return;}
  [media pauseAllMediaPlaybackWithCompletionHandler:nil];media.hidden=YES;
  if(player.playing)[player pause];else{if(player.currentTime>=player.duration)player.currentTime=0;[player play];}
  [self update:nil];
}
@end
@interface StudioScene:UIResponder <UIWindowSceneDelegate>
@property(strong) UIWindow *window;
@property(strong) Dashboard *dashboard;
@end
@implementation StudioScene
-(void)scene:(UIWindowScene*)scene willConnectToSession:(id)session options:(id)options {
  self.window=[[UIWindow alloc] initWithWindowScene:scene];self.dashboard=[Dashboard new];
  self.window.rootViewController=self.dashboard;[self.window makeKeyAndVisible];
}
-(void)sceneDidBecomeActive:(id)s { [self.dashboard foreground:YES]; }
-(void)sceneWillResignActive:(id)s { [self.dashboard foreground:NO]; }
@end
@interface StudioApp:UIResponder <UIApplicationDelegate>
@end
@implementation StudioApp
-(BOOL)application:(UIApplication*)app didFinishLaunchingWithOptions:(NSDictionary*)opts{return YES;}
@end
int main(int argc,char **argv){@autoreleasepool{return UIApplicationMain(argc,argv,nil,NSStringFromClass([StudioApp class]));}}
