#import <UIKit/UIKit.h>

#ifdef __cplusplus
extern "C" {
#endif
NSDictionary *GMDefaults(void);
id   GMGetPref(NSString *key);
void GMSetPref(NSString *key, id value);
void GMSaveLayout(void);
void GMRestoreAndRespring(void);
void GMRespring(void);
void GMEditorToggle(UIView *host);
void GMEditorShow(UIView *host);
void GMLaunchBundle(NSString *bid);
void GMWidgetsLayout(UIView *root);
void GMWidgetsPrefsChanged(UIView *root);
void GMWidgetsScrolled(UIScrollView *sv);
#ifdef __cplusplus
}
#endif
