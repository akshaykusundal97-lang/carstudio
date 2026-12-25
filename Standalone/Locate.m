#import "Platform.h"
@interface NSExtensionContext:NSObject
@property(readonly) NSArray *inputItems;
-(void)completeRequestReturningItems:(NSArray*)items completionHandler:(void(^)(BOOL))handler;
@end
@interface NSExtensionItem:NSObject
@property(readonly) NSArray *attachments;
@end
@interface NSItemProvider:NSObject
-(BOOL)canLoadObjectOfClass:(Class)c;
-(id)loadObjectOfClass:(Class)c completionHandler:(void(^)(id,id))callback;
@end
@interface NSOperationQueue(Work)
-(void)addOperationWithBlock:(void(^)(void))block;
@end
@interface UIViewController(Extension)
@property(readonly) NSExtensionContext *extensionContext;
@end
@interface FindAddress:UIViewController <UITextFieldDelegate> {
  MKMapView *map;
  MKLocalSearch *search;
  MKPointAnnotation *pin;
  UITextField *query;
  UILabel *title,*result;
  UIButton *done;
}
@end
@implementation FindAddress
-(void)viewDidLoad {
  [super viewDidLoad];
  UIView *v=self.view; v.overrideUserInterfaceStyle=2;
  v.backgroundColor=[UIColor colorWithRed:0.04 green:0.075 blue:0.12 alpha:1];
  title=[UILabel new];title.text=@"Car Studio";title.font=[UIFont systemFontOfSize:22 weight:0.5];[v addSubview:title];
  query=[UITextField new];query.placeholder=@"Place or address";query.returnKeyType=6;
  query.borderStyle=3;query.delegate=self;query.clearButtonMode=1;[v addSubview:query];
  done=[UIButton buttonWithType:1];[done setTitle:@"Done" forState:0]; [done addTarget:self action:@selector(finish) forControlEvents:64];[v addSubview:done];
  result=[UILabel new];result.text=@"Search a place on Apple Maps";result.font=[UIFont systemFontOfSize:15 weight:0.3];
  result.textColor=[UIColor colorWithRed:0.5 green:0.88 blue:1 alpha:1];[v addSubview:result];
  map=[MKMapView new];map.clipsToBounds=YES;map.layer.cornerRadius=18;[v addSubview:map];
  NSExtensionItem *item=self.extensionContext.inputItems.firstObject;
  NSItemProvider *provider=item.attachments.firstObject;
  if([provider canLoadObjectOfClass:[NSString class]]){
    [provider loadObjectOfClass:[NSString class] completionHandler:^(id value,id e){
      [[NSOperationQueue mainQueue] addOperationWithBlock:^{
        NSString *s=value;
        if(!e&&s.length&&s.length<=250){
          self->query.text=s;
          self->result.text=@"Tap Search to locate this place";
        }
      }];
    }];
  }
}
-(void)viewDidLayoutSubviews {
  [super viewDidLayoutSubviews];Insets a=self.view.safeAreaInsets;
  double x=16+a.left,y=10+a.top,w=self.view.bounds.size.w-a.right-16-x,h=self.view.bounds.size.h-y-a.bottom-12;
  title.frame=box(x,y,w-74,44);done.frame=box(x+w-62,y,62,44);
  query.frame=box(x,y+52,w,40);result.frame=box(x,y+96,w,32);
  map.frame=box(x,y+134,w,h>135?h-134:1);
}
-(BOOL)textFieldShouldReturn:(UITextField*)f {
  [f resignFirstResponder]; if(!f.text.length)return YES;
  [search cancel];if(pin)[map removeAnnotation:pin];
  MKLocalSearchRequest *r=[MKLocalSearchRequest new]; r.naturalLanguageQuery=f.text;
  search=[[MKLocalSearch alloc] initWithRequest:r];__weak MKLocalSearch *task=search;
  result.text=@"Searching…";
  [search startWithCompletionHandler:^(MKLocalSearchResponse *response,id error){
    if(task!=self->search)return;
    MKMapItem *item=response.mapItems.firstObject;
    if(!item){self->result.text=@"No result. Try a city or a street.";return;}
    self->result.text=item.name;self->pin=[MKPointAnnotation new];self->pin.coordinate=item.placemark.coordinate;
    self->pin.title=item.name;[self->map addAnnotation:self->pin];
    [self->map setRegion:(Region){self->pin.coordinate,{0.02,0.02}} animated:YES];
  }];
  return YES;
}
-(void)finish {
  [search cancel]; [self.extensionContext completeRequestReturningItems:@[] completionHandler:nil];
}
@end
