#import "P12Moteur.h"
#import <dlfcn.h>
#import <mach/mach.h>
#import <objc/message.h>

// Méthodes utilisées, redéclarées ici : les en-têtes de WebKit sont absents du SDK tvOS.
@protocol P12Web <NSObject>
- (instancetype)initWithFrame:(CGRect)frame configuration:(id)configuration;
- (id)loadRequest:(NSURLRequest *)request;
- (id)reload;
- (UIScrollView *)scrollView;
- (id)configuration;
- (void)setNavigationDelegate:(id)delegate;
- (void)setUIDelegate:(id)delegate;
- (void)setCustomUserAgent:(NSString *)agent;
- (void)setInspectable:(BOOL)oui;
- (void)evaluateJavaScript:(NSString *)js completionHandler:(void (^)(id, NSError *))rappel;
- (void)takeSnapshotWithConfiguration:(id)configuration completionHandler:(void (^)(UIImage *, NSError *))rappel;
@end
@protocol P12Configuration <NSObject>
- (void)setAllowsInlineMediaPlayback:(BOOL)oui;
- (void)setMediaTypesRequiringUserActionForPlayback:(NSUInteger)types;
- (id)userContentController;
- (id)websiteDataStore;
@end
@protocol P12Controleur <NSObject>
- (void)addUserScript:(id)script;
- (void)addScriptMessageHandler:(id)handler name:(NSString *)nom;
- (void)removeScriptMessageHandlerForName:(NSString *)nom;
@end
@protocol P12Script <NSObject>
- (instancetype)initWithSource:(NSString *)source injectionTime:(NSInteger)moment forMainFrameOnly:(BOOL)principal;
@end
@protocol P12Magasin <NSObject>
- (id)httpCookieStore;
- (void)setCookie:(NSHTTPCookie *)cookie completionHandler:(void (^)(void))rappel;
@end
@protocol P12Ancien <NSObject>
- (void)setDelegate:(id)delegate;
- (void)setAllowsInlineMediaPlayback:(BOOL)oui;
- (void)setMediaPlaybackRequiresUserAction:(BOOL)oui;
- (NSString *)stringByEvaluatingJavaScriptFromString:(NSString *)js;
@end

// Le contrôleur de scripts garde son destinataire en mémoire : ce relais évite que le moteur se retienne lui-même.
@interface P12Relais : NSObject
@property (nonatomic, weak) P12Moteur *moteur;
@end

@interface P12Moteur ()
@property (nonatomic, strong, nullable) UIView *vue;
@property (nonatomic, copy) NSString *nom;
@property (nonatomic, copy) NSString *script;
@property (nonatomic, strong) NSURL *adresse;
@property (nonatomic, strong, nullable) NSTimer *releve;
@property (nonatomic, strong) P12Relais *relais;
@property (nonatomic, strong, nullable) NSTimer *mesure;
@property (nonatomic, strong) NSMutableArray<NSString *> *memoires; // 12 derniers relevés, un par seconde
- (void)dire:(NSString *)type donnees:(nullable NSString *)donnees;
@end

@implementation P12Relais
- (void)userContentController:(id)controleur didReceiveScriptMessage:(id)message {
  id corps = [message valueForKey:@"body"];
  [self.moteur dire:@"message" donnees:[corps isKindOfClass:NSString.class] ? corps : [corps description]];
}
@end

@implementation P12Moteur

- (instancetype)initAvecScript:(NSString *)script agent:(NSString *)agent force:(NSString *)force {
  if (self = [super init]) {
    _script = [script copy];
    _nom = @"aucun";
    _relais = [P12Relais new];
    _relais.moteur = self;
    if (![force isEqualToString:@"UIWebView"]) [self creerModerne:agent];
    if (!_vue) [self creerAncien:agent];
    _vue.userInteractionEnabled = NO; // la télécommande passe par l'appli, qui envoie les touches à la page
    _vue.backgroundColor = UIColor.blackColor;
    _vue.opaque = YES;
  }
  return self;
}

- (void)creerModerne:(NSString *)agent {
  if (!NSClassFromString(@"WKWebView")) {
    for (NSString *c in @[@"/System/Library/Frameworks/WebKit.framework/WebKit", @"/System/Library/PrivateFrameworks/WebKit.framework/WebKit", @"/System/Library/StagedFrameworks/Safari/WebKit.framework/WebKit"]) {
      if (dlopen(c.UTF8String, RTLD_NOW | RTLD_GLOBAL) && NSClassFromString(@"WKWebView")) break;
    }
  }
  Class Vue = NSClassFromString(@"WKWebView"), Configuration = NSClassFromString(@"WKWebViewConfiguration"), Script = NSClassFromString(@"WKUserScript");
  if (!Vue || !Configuration || !Script) return;
  @try {
    id<P12Configuration> c = [Configuration new];
    if ([c respondsToSelector:@selector(setAllowsInlineMediaPlayback:)]) [c setAllowsInlineMediaPlayback:YES];
    if ([c respondsToSelector:@selector(setMediaTypesRequiringUserActionForPlayback:)]) [c setMediaTypesRequiringUserActionForPlayback:0];
    id<P12Controleur> u = [c userContentController];
    [u addScriptMessageHandler:self.relais name:@"p12"];
    [u addUserScript:[(id<P12Script>)[Script alloc] initWithSource:self.script injectionTime:0 forMainFrameOnly:YES]];
    id<P12Web> v = [(id<P12Web>)[Vue alloc] initWithFrame:UIScreen.mainScreen.bounds configuration:c];
    if (!v) return;
    [v setNavigationDelegate:self];
    [v setUIDelegate:self];
    if (agent.length && [v respondsToSelector:@selector(setCustomUserAgent:)]) [v setCustomUserAgent:agent];
    if ([v respondsToSelector:@selector(setInspectable:)]) [v setInspectable:YES];
    self.vue = (UIView *)v;
    self.nom = @"WKWebView";
    self.memoires = [NSMutableArray array];
    __weak typeof(self) moi = self;
    self.mesure = [NSTimer scheduledTimerWithTimeInterval:1 repeats:YES block:^(NSTimer *t) { [moi mesurer]; }];
    [self reglerDefilement:[v scrollView]];
  } @catch (NSException *e) { self.vue = nil; [self plusTard:e.reason]; }
}

- (void)creerAncien:(NSString *)agent {
  Class Vue = NSClassFromString(@"UIWebView");
  if (!Vue) return;
  @try {
    if (agent.length) [NSUserDefaults.standardUserDefaults registerDefaults:@{@"UserAgent": agent}];
    UIView *v = [(UIView *)[Vue alloc] initWithFrame:UIScreen.mainScreen.bounds];
    id<P12Ancien> a = (id<P12Ancien>)v;
    [a setDelegate:self];
    if ([a respondsToSelector:@selector(setAllowsInlineMediaPlayback:)]) [a setAllowsInlineMediaPlayback:YES];
    if ([a respondsToSelector:@selector(setMediaPlaybackRequiresUserAction:)]) [a setMediaPlaybackRequiresUserAction:NO];
    self.vue = v;
    self.nom = @"UIWebView";
    [self reglerDefilement:[(id<P12Web>)v scrollView]];
    // pas de messages de la page vers l'appli avec cet ancien moteur : ils sont relevés
    __weak typeof(self) moi = self;
    self.releve = [NSTimer scheduledTimerWithTimeInterval:0.15 repeats:YES block:^(NSTimer *t) { [moi relever]; }];
  } @catch (NSException *e) { self.vue = nil; [self plusTard:e.reason]; }
}

- (void)reglerDefilement:(UIScrollView *)s {
  s.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
  s.showsVerticalScrollIndicator = NO;
  s.showsHorizontalScrollIndicator = NO;
}

- (void)plusTard:(NSString *)erreur { dispatch_async(dispatch_get_main_queue(), ^{ [self dire:@"erreur" donnees:erreur]; }); }
- (void)dire:(NSString *)type donnees:(NSString *)donnees { if (self.surEvenement) self.surEvenement(type, donnees ?: @""); }

// Mémoire de l'Apple TV, en Mo : « libre/récupérable/appli ». Sert à savoir si un arrêt de la page vient de là.
static NSString *P12Memoire(void) {
  vm_statistics64_data_t v;
  mach_msg_type_number_t n = HOST_VM_INFO64_COUNT;
  mach_port_t hote = mach_host_self();
  kern_return_t k = host_statistics64(hote, HOST_VM_INFO64, (host_info64_t)&v, &n);
  mach_port_deallocate(mach_task_self(), hote);
  if (k != KERN_SUCCESS) return @"?";
  task_vm_info_data_t t;
  mach_msg_type_number_t m = TASK_VM_INFO_COUNT;
  BOOL lu = task_info(mach_task_self(), TASK_VM_INFO, (task_info_t)&t, &m) == KERN_SUCCESS;
  unsigned long long page = vm_kernel_page_size, mo = 1048576;
  return [NSString stringWithFormat:@"%llu/%llu/%llu", v.free_count * page / mo, (unsigned long long)v.inactive_count * page / mo, lu ? (unsigned long long)t.phys_footprint / mo : 0ULL];
}
- (void)mesurer {
  [self.memoires addObject:P12Memoire()];
  if (self.memoires.count > 12) [self.memoires removeObjectAtIndex:0];
}

- (void)relever {
  NSString *j = [(id<P12Ancien>)self.vue stringByEvaluatingJavaScriptFromString:@"window.__p12file&&__p12file.length?JSON.stringify(__p12file.splice(0)):''"];
  if (!j.length) return;
  NSArray *l = [NSJSONSerialization JSONObjectWithData:[j dataUsingEncoding:NSUTF8StringEncoding] options:0 error:nil];
  if (![l isKindOfClass:NSArray.class]) return;
  for (id m in l) if ([m isKindOfClass:NSString.class]) [self dire:@"message" donnees:m];
}

// L'accès déjà donné à l'appli (cookies) vaut aussi pour la page.
- (void)charger:(NSURL *)url {
  self.adresse = url;
  NSURLRequest *r = [NSURLRequest requestWithURL:url cachePolicy:NSURLRequestUseProtocolCachePolicy timeoutInterval:20];
  if (![self.nom isEqualToString:@"WKWebView"]) { [(id<P12Web>)self.vue loadRequest:r]; return; }
  id<P12Magasin> magasin = nil;
  @try { magasin = [[(id<P12Configuration>)[(id<P12Web>)self.vue configuration] websiteDataStore] httpCookieStore]; } @catch (NSException *e) { [self dire:@"erreur" donnees:e.reason]; }
  dispatch_group_t g = dispatch_group_create();
  if (magasin) for (NSHTTPCookie *c in [NSHTTPCookieStorage.sharedHTTPCookieStorage cookiesForURL:url]) {
    dispatch_group_enter(g);
    [magasin setCookie:c completionHandler:^{ dispatch_group_leave(g); }];
  }
  __block BOOL parti = NO;
  __weak typeof(self) moi = self;
  void (^partir)(void) = ^{ if (parti) return; parti = YES; [(id<P12Web>)moi.vue loadRequest:r]; };
  dispatch_group_notify(g, dispatch_get_main_queue(), partir);
  dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 2 * NSEC_PER_SEC), dispatch_get_main_queue(), partir);
}
- (void)recharger { if (self.adresse) [self charger:self.adresse]; }

static NSString *P12Texte(id r) {
  if (!r || r == NSNull.null) return nil;
  return [r isKindOfClass:NSString.class] ? r : [r description];
}
- (void)executer:(NSString *)js rappel:(void (^)(NSString *, NSString *))rappel {
  if ([self.nom isEqualToString:@"WKWebView"]) [(id<P12Web>)self.vue evaluateJavaScript:js completionHandler:^(id r, NSError *e) { rappel(P12Texte(r), e.localizedDescription); }];
  else if (self.vue) rappel([(id<P12Ancien>)self.vue stringByEvaluatingJavaScriptFromString:js], nil);
  else rappel(nil, @"Aucun moteur web");
}

- (void)capturer:(CGFloat)largeur rappel:(void (^)(NSString *))rappel {
  void (^rendre)(UIImage *) = ^(UIImage *i) {
    if (!i || i.size.width < 1) return rappel(nil);
    CGSize t = CGSizeMake(largeur, largeur * i.size.height / i.size.width);
    UIGraphicsImageRendererFormat *f = [UIGraphicsImageRendererFormat defaultFormat];
    f.scale = 1;
    UIImage *petit = [[[UIGraphicsImageRenderer alloc] initWithSize:t format:f] imageWithActions:^(UIGraphicsImageRendererContext *c) { [i drawInRect:CGRectMake(0, 0, t.width, t.height)]; }];
    rappel([UIImageJPEGRepresentation(petit, 0.7) base64EncodedStringWithOptions:0]);
  };
  if ([self.nom isEqualToString:@"WKWebView"]) { [(id<P12Web>)self.vue takeSnapshotWithConfiguration:nil completionHandler:^(UIImage *i, NSError *e) { rendre(i); }]; return; }
  if (!self.vue) return rappel(nil);
  UIView *v = self.vue;
  rendre([[[UIGraphicsImageRenderer alloc] initWithSize:v.bounds.size] imageWithActions:^(UIGraphicsImageRendererContext *c) { [v drawViewHierarchyInRect:v.bounds afterScreenUpdates:NO]; }]);
}

- (void)arreter {
  [self.releve invalidate];
  self.releve = nil;
  [self.mesure invalidate];
  self.mesure = nil;
  self.surEvenement = nil;
  if ([self.nom isEqualToString:@"WKWebView"]) {
    [(id<P12Web>)self.vue setNavigationDelegate:nil];
    [(id<P12Web>)self.vue setUIDelegate:nil];
    [[(id<P12Configuration>)[(id<P12Web>)self.vue configuration] userContentController] removeScriptMessageHandlerForName:@"p12"];
  } else if (self.vue) [(id<P12Ancien>)self.vue setDelegate:nil];
  [self.vue removeFromSuperview];
}

// ---- événements de WKWebView
- (void)webView:(id)w didFinishNavigation:(id)n { [self dire:@"charge" donnees:self.adresse.absoluteString]; }
- (void)webView:(id)w didFailProvisionalNavigation:(id)n withError:(NSError *)e { if (e.code != NSURLErrorCancelled) [self dire:@"echec" donnees:e.localizedDescription]; }
- (void)webView:(id)w didFailNavigation:(id)n withError:(NSError *)e { if (e.code != NSURLErrorCancelled) [self dire:@"echec" donnees:e.localizedDescription]; }
- (void)webViewWebContentProcessDidTerminate:(id)w { [self dire:@"echec" donnees:@"La page s’est arrêtée"]; }
// Variante privée : WebKit la préfère à la précédente et donne le motif. Un arrêt par tvOS faute de mémoire peut aussi être annoncé comme un plantage : d'où les relevés de mémoire.
- (void)_webView:(id)w webContentProcessDidTerminateWithReason:(NSInteger)motif {
  NSArray *noms = @[@"limite de mémoire", @"limite de calcul", @"demande de l’appli", @"plantage ou arrêt par tvOS", @"trop de plantages"];
  NSString *nom = motif >= 0 && motif < (NSInteger)noms.count ? noms[motif] : [NSString stringWithFormat:@"motif %ld", (long)motif];
  [self mesurer];
  [self dire:@"echec" donnees:[NSString stringWithFormat:@"La page s’est arrêtée (%@ ; Mo libre/récupérable/appli : %@)", nom, [self.memoires componentsJoinedByString:@" "]]];
}
- (void)webView:(id)w runJavaScriptAlertPanelWithMessage:(NSString *)m initiatedByFrame:(id)f completionHandler:(void (^)(void))ok { [self question:m seul:YES reponse:^(BOOL oui) { ok(); }]; }
- (void)webView:(id)w runJavaScriptConfirmPanelWithMessage:(NSString *)m initiatedByFrame:(id)f completionHandler:(void (^)(BOOL))ok { [self question:m seul:NO reponse:ok]; }
- (void)question:(NSString *)texte seul:(BOOL)seul reponse:(void (^)(BOOL))reponse {
  UIViewController *h = self.vue.window.rootViewController;
  while (h.presentedViewController) h = h.presentedViewController;
  if (!h) return reponse(NO);
  UIAlertController *a = [UIAlertController alertControllerWithTitle:@"P12Stream" message:texte preferredStyle:UIAlertControllerStyleAlert];
  [a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x) { reponse(YES); }]];
  if (!seul) [a addAction:[UIAlertAction actionWithTitle:@"Annuler" style:UIAlertActionStyleCancel handler:^(UIAlertAction *x) { reponse(NO); }]];
  [h presentViewController:a animated:YES completion:nil];
}

// ---- événements de UIWebView
- (void)webViewDidFinishLoad:(id)w {
  [(id<P12Ancien>)w stringByEvaluatingJavaScriptFromString:self.script];
  [self dire:@"charge" donnees:self.adresse.absoluteString];
}
- (void)webView:(id)w didFailLoadWithError:(NSError *)e { if (e.code != NSURLErrorCancelled) [self dire:@"echec" donnees:e.localizedDescription]; }
@end
