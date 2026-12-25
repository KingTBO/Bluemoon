#!/usr/bin/env python3
"""Preview machine only (.github/workflows/ios-cn.yml, job "preview"): makes the ali_auth plugin open Alibaba's own
"debug the sign-in page" call (debugLoginUIWithController), which draws the one-tap sheet with a made-up number and
needs no SIM, so the sheet can be photographed in the iPhone simulator. Never run for a build that ships.

  python3 tool/onetap_preview_patch.py <path to the ali_auth package>

ONETAP_STYLE in the app's environment picks the look: plain (without ios/Runner/OneTapSkin.swift), light, or the dark
one. With ONETAP_TAP=login in the app's environment the patched plugin also presses the sign-in button after 3 s (to show
what an unticked agreement brings up); ONETAP_TAP=tick ticks the agreement box instead; ONETAP_TAP=other and
ONETAP_TAP=close press our own 其他手机号登录 and ✕ (ios/Runner/OneTapSkin.swift), to see that the app hears them.
"""
import re, sys

root = sys.argv[1].rstrip('/')
p = f'{root}/ios/Classes/AliAuthPlugin.m'
s = open(p, encoding='utf-8').read()
anchor = '_model = [PNSBuildModelUtils buildModelWithStyle: dic target:self selector:@selector(btnClick:)];'
if s.count(anchor) != 1:
    sys.exit('onetap_preview_patch: the plugin changed, anchor not found once')
add = r'''
    {
      // which look to photograph: "plain" leaves the sheet as the plugin draws it, "light" asks for the light look
      NSString *style = [[NSProcessInfo processInfo].environment objectForKey:@"ONETAP_STYLE"] ?: @"";
      NSMutableDictionary *styled = [dic mutableCopy];
      if ([style isEqualToString:@"plain"]) {
        [styled removeObjectForKey:@"qbLook"];
      } else if ([style containsString:@"light"] && [[styled objectForKey:@"qbLook"] isKindOfClass:[NSDictionary class]]) {
        NSMutableDictionary *look = [[styled objectForKey:@"qbLook"] mutableCopy];
        [look setObject:@NO forKey:@"dark"];
        [styled setObject:look forKey:@"qbLook"];
      }
      _model = [PNSBuildModelUtils buildModelWithStyle: styled target:self selector:@selector(btnClick:)];
      AliAuthPlugin *me = self;
      dispatch_async(dispatch_get_main_queue(), ^{
        [me updateCarrierSloganForModel: me->_model];
        [[TXCommonHandler sharedInstance] debugLoginUIWithController:[me findCurrentViewController] model:me->_model complete:^(NSDictionary * _Nonnull resultDic) {
          NSString *code = [resultDic objectForKey:@"resultCode"];
          if ([PNSCodeLoginControllerClickCheckBoxBtn isEqualToString:code]) {
            me->_isChecked = [[resultDic objectForKey:@"isChecked"] boolValue];
          }
          [me showResult:resultDic];
        }];
        NSString *tap = [[NSProcessInfo processInfo].environment objectForKey:@"ONETAP_TAP"];
        if (tap.length > 0) {
          dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            NSString *want = [me->_callData.arguments stringValueForKey:@"logBtnText" defaultValue:@""];
            NSMutableArray<UIView *> *todo = [NSMutableArray array];
            for (UIWindow *w in UIApplication.sharedApplication.windows) { [todo addObject:w]; }
            UIViewController *top = [me findCurrentViewController];
            if (top.view) { [todo addObject:top.view]; }
            NSMutableString *seen = [NSMutableString string];
            while (todo.count > 0) {
              UIView *v = todo.firstObject; [todo removeObjectAtIndex:0];
              [todo addObjectsFromArray:v.subviews];
              if (![v isKindOfClass:[UIButton class]]) { continue; }
              UIButton *b = (UIButton *)v;
              NSString *t = [b attributedTitleForState:UIControlStateNormal].string ?: ([b titleForState:UIControlStateNormal] ?: @"");
              [seen appendFormat:@"[%@ %@ %@] ", NSStringFromClass([b class]), t, NSStringFromCGRect([b convertRect:b.bounds toView:nil])];
              BOOL login = [tap isEqualToString:@"login"] && want.length > 0 && [t isEqualToString:want];
              BOOL tick = [tap isEqualToString:@"tick"] && t.length == 0 && b.bounds.size.width <= 44 && b.bounds.size.width == b.bounds.size.height && [b convertRect:b.bounds toView:nil].origin.x < 80;
              BOOL other = [tap isEqualToString:@"other"] && [t isEqualToString:@"其他手机号登录"];
              BOOL close = [tap isEqualToString:@"close"] && b.tag == 1 && [b.accessibilityLabel isEqualToString:@"关闭"];
              if (login || tick || other || close) { [b sendActionsForControlEvents:UIControlEventTouchUpInside]; break; }
            }
            NSLog(@"onetap-preview buttons: %@", seen);
          });
        }
      });
      return;
    }'''
s = s.replace(anchor, add)
open(p, 'w', encoding='utf-8').write(s)

# the plugin asks for Intel-only simulator builds; the preview machine is Apple silicon
q = f'{root}/ios/ali_auth.podspec'
t = open(q, encoding='utf-8').read()
t = t.replace(", 'VALID_ARCHS[sdk=iphonesimulator*]' => 'x86_64'", '')
open(q, 'w', encoding='utf-8').write(t)
print('onetap_preview_patch: done')
