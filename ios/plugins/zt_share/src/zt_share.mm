// ZtShareNative：iOS 系统分享面板（UIActivityViewController）。GDScript 用 Engine.get_singleton("ZtShareNative").share(text)。
// 编译见 build.sh（Linux 上用 clang + iPhoneOS SDK + Godot 4.3-stable 头文件）。
#include "core/config/engine.h"
#include "core/object/class_db.h"
#import <UIKit/UIKit.h>

class ZtShareNative : public Object {
	GDCLASS(ZtShareNative, Object);

protected:
	static void _bind_methods() {
		ClassDB::bind_method(D_METHOD("share", "text"), &ZtShareNative::share);
	}

public:
	void share(const String &p_text) {
		NSString *s = [NSString stringWithUTF8String:p_text.utf8().get_data()];
		dispatch_async(dispatch_get_main_queue(), ^{
			UIViewController *vc = nil;
			for (UIScene *sc in UIApplication.sharedApplication.connectedScenes) {
				if ([sc isKindOfClass:[UIWindowScene class]]) {
					for (UIWindow *w in ((UIWindowScene *)sc).windows) {
						if (w.isKeyWindow) { vc = w.rootViewController; }
					}
				}
			}
			if (vc == nil) { vc = UIApplication.sharedApplication.windows.firstObject.rootViewController; }
			while (vc.presentedViewController) { vc = vc.presentedViewController; }
			if (vc == nil) { return; }
			UIActivityViewController *av = [[UIActivityViewController alloc] initWithActivityItems:@[ s ] applicationActivities:nil];
			// iPad 上必须指定弹出位置，否则会崩
			UIPopoverPresentationController *pop = av.popoverPresentationController;
			if (pop) {
				pop.sourceView = vc.view;
				CGRect b = vc.view.bounds;
				pop.sourceRect = CGRectMake(CGRectGetMidX(b), CGRectGetMidY(b), 1, 1);
				pop.permittedArrowDirections = 0;
			}
			[vc presentViewController:av animated:YES completion:nil];
		});
	}
};

static ZtShareNative *zt_share_inst = nullptr;

void zt_share_init() {
	zt_share_inst = memnew(ZtShareNative);
	Engine::get_singleton()->add_singleton(Engine::Singleton("ZtShareNative", zt_share_inst));
}

void zt_share_deinit() {
	if (zt_share_inst) {
		memdelete(zt_share_inst);
		zt_share_inst = nullptr;
	}
}
