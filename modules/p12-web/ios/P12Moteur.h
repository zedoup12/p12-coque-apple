#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

/// Moteur web de l'Apple TV. tvOS n'a pas de vue web publique : la classe est cherchée au lancement (WKWebView, sinon UIWebView).
@interface P12Moteur : NSObject
@property (nonatomic, readonly, nullable) UIView *vue;
@property (nonatomic, readonly) NSString *nom; // « WKWebView », « UIWebView » ou « aucun »
@property (nonatomic, copy, nullable) void (^surEvenement)(NSString *type, NSString *donnees);
- (instancetype)initAvecScript:(NSString *)script agent:(NSString *)agent force:(NSString *)force;
- (void)charger:(NSURL *)url;
- (void)recharger;
- (void)executer:(NSString *)js rappel:(void (^)(NSString *_Nullable resultat, NSString *_Nullable erreur))rappel;
- (void)capturer:(CGFloat)largeur rappel:(void (^)(NSString *_Nullable jpeg))rappel;
- (void)arreter;
@end

NS_ASSUME_NONNULL_END
