#import <Cocoa/Cocoa.h>
#import <MediaPlayer/MediaPlayer.h>
#import <WebKit/WebKit.h>
@interface Player : NSObject<NSApplicationDelegate,WKNavigationDelegate,WKUIDelegate,WKDownloadDelegate,WKScriptMessageHandler>
@property BOOL connected;
@property(strong) NSWindow *window;
@property(strong) NSTextField *status;
@property(strong) WKWebView *web;
@property(strong) NSURL *testFolder;
@property(strong) NSURL *page;
@property BOOL didChoose;
@property BOOL pinned;
-(void)clean;
@end
@implementation Player
-(NSURL*)settingsFile{
 NSURL *base=[NSFileManager.defaultManager URLsForDirectory:NSApplicationSupportDirectory inDomains:NSUserDomainMask].firstObject;
 return [[base URLByAppendingPathComponent:NSBundle.mainBundle.bundleIdentifier isDirectory:YES] URLByAppendingPathComponent:@"playback.json"];
}
-(void)setupPreferences:(WKWebViewConfiguration*)cfg{
 NSData *saved=self.testFolder?nil:[NSData dataWithContentsOfURL:self.settingsFile];
 [cfg.userContentController addScriptMessageHandler:self name:@"lycheePreferences"];
 if(!saved||saved.length>1000000)return;
 NSDictionary *prefs=[NSJSONSerialization JSONObjectWithData:saved options:0 error:nil];
 if(![prefs isKindOfClass:NSDictionary.class]||![prefs[@"favorites"] isKindOfClass:NSArray.class]||![prefs[@"recent"] isKindOfClass:NSArray.class]||![prefs[@"offsets"] isKindOfClass:NSDictionary.class])return;
 NSString *script=[NSString stringWithFormat:@"window.lycheeSaved=JSON.parse(new TextDecoder().decode(Uint8Array.from(atob('%@'), c=>c.charCodeAt(0))))",[saved base64EncodedStringWithOptions:0]];
 [cfg.userContentController addUserScript:[[WKUserScript alloc]initWithSource:script injectionTime:WKUserScriptInjectionTimeAtDocumentStart forMainFrameOnly:YES]];
}

-(void)performPlayback:(NSInteger)index{
 if(!self.web||index<0||index>=6)return;
 NSArray *actions=@[@"$('prev').click()", @"$('toggle').click()", @"$('next').click()", @"transport.play()", @"transport.pause()", @"transport.stop()"];
 [self.web evaluateJavaScript:actions[index] completionHandler:nil];
}
-(void)playbackMenu:(NSMenuItem*)item{[self performPlayback:item.tag];}
-(void)connectRemote{
 if(self.connected)return;
 self.connected=YES;
 MPRemoteCommandCenter *center=MPRemoteCommandCenter.sharedCommandCenter;
 NSArray *commands=@[center.previousTrackCommand,center.togglePlayPauseCommand,center.nextTrackCommand,center.playCommand,center.pauseCommand,center.stopCommand];
 __weak Player *owner=self;
 [commands enumerateObjectsUsingBlock:^(MPRemoteCommand *command,NSUInteger idx,BOOL *stop){
  command.enabled=YES;
  [command addTargetWithHandler:^MPRemoteCommandHandlerStatus(MPRemoteCommandEvent *event){
   dispatch_async(dispatch_get_main_queue(),^{[owner performPlayback:idx];});
   return MPRemoteCommandHandlerStatusSuccess;
  }];
 }];
}
-(void)userContentController:(WKUserContentController*)controller didReceiveScriptMessage:(WKScriptMessage*)message{
 if(message.webView!=self.web||!message.frameInfo.mainFrame||![message.body isKindOfClass:NSDictionary.class])return;
 NSDictionary *info=message.body;
 if([message.name isEqualToString:@"lycheePreferences"]){
  if(self.testFolder)return;
  NSURL *url=self.settingsFile;
  NSData *json=[NSJSONSerialization dataWithJSONObject:info options:0 error:nil];
  if(!json||json.length>1000000)return;
  [NSFileManager.defaultManager createDirectoryAtURL:url.URLByDeletingLastPathComponent withIntermediateDirectories:YES attributes:nil error:nil];
  if(![json writeToURL:url atomically:YES])NSLog(@"无法保存播放器设置");
  return;
 }
 if(![info[@"title"] isKindOfClass:NSString.class]||![info[@"artist"] isKindOfClass:NSString.class]||![info[@"album"] isKindOfClass:NSString.class])return;
 BOOL playing=[info[@"playing"] boolValue];
 if(!playing&&!self.connected)return;
 [self connectRemote];
 if(self.testFolder)return;
 MPNowPlayingInfoCenter *now=MPNowPlayingInfoCenter.defaultCenter;
 now.nowPlayingInfo=@{MPMediaItemPropertyTitle:info[@"title"],MPMediaItemPropertyArtist:info[@"artist"],MPMediaItemPropertyAlbumTitle:info[@"album"],MPMediaItemPropertyPlaybackDuration:@([info[@"duration"] doubleValue]),MPNowPlayingInfoPropertyElapsedPlaybackTime:@([info[@"position"] doubleValue]),MPNowPlayingInfoPropertyPlaybackRate:@(playing?1:0)};
 now.playbackState=playing?MPNowPlayingPlaybackStatePlaying:MPNowPlayingPlaybackStatePaused;
}

-(void)observeValueForKeyPath:(NSString*)key ofObject:(id)obj change:(NSDictionary*)change context:(void*)ctx{
 if(obj==self.web&&self.web.title.length)self.window.title=self.web.title;
}
-(void)clean{if(self.page){[NSFileManager.defaultManager removeItemAtURL:self.page error:nil];self.page=nil;}}
-(void)applicationWillTerminate:(NSNotification*)n{[self clean];}
-(BOOL)applicationShouldTerminateAfterLastWindowClosed:(NSApplication*)app{return YES;}
-(BOOL)applicationShouldHandleReopen:(NSApplication*)app hasVisibleWindows:(BOOL)visible {
 [self.window makeKeyAndOrderFront:nil];return YES;
}
-(void)togglePin:(NSMenuItem*)sender{
 self.pinned=!self.pinned;
 self.window.level=self.pinned?NSFloatingWindowLevel:NSNormalWindowLevel;
 sender.state=self.pinned?NSControlStateValueOn:NSControlStateValueOff;
 if(!self.testFolder)[NSUserDefaults.standardUserDefaults setBool:self.pinned forKey:@"pin"];
}
-(void)applicationDidFinishLaunching:(NSNotification*)note {
 NSMenu *bar=[NSMenu new];
 NSMenu *menu=[NSMenu new];
 [bar addItemWithTitle:@"" action:nil keyEquivalent:@""].submenu=menu;
 [menu addItemWithTitle:@"关于 Lychee" action:@selector(orderFrontStandardAboutPanel:) keyEquivalent:@""];
 [menu addItemWithTitle:@"隐藏 Lychee" action:@selector(hide:) keyEquivalent:@"h"];
 NSMenu *library=[[NSMenu alloc]initWithTitle:@"曲库"];
 [bar addItemWithTitle:@"曲库" action:nil keyEquivalent:@""].submenu=library;
 [library addItemWithTitle:@"选择音乐文件夹…" action:@selector(choose:) keyEquivalent:@"o"].target=self;
 [library addItemWithTitle:@"关闭窗口" action:@selector(performClose:) keyEquivalent:@"w"];
 [menu addItemWithTitle:@"退出 Lychee" action:@selector(terminate:) keyEquivalent:@"q"];
 NSMenu *edit=[[NSMenu alloc]initWithTitle:@"编辑"];
 [bar addItemWithTitle:@"编辑" action:nil keyEquivalent:@""].submenu=edit;
 [edit addItemWithTitle:@"撤销" action:@selector(undo:) keyEquivalent:@"z"];
 [edit addItemWithTitle:@"重做" action:@selector(redo:) keyEquivalent:@"Z"];
 [edit addItemWithTitle:@"剪切" action:@selector(cut:) keyEquivalent:@"x"];
 [edit addItemWithTitle:@"复制" action:@selector(copy:) keyEquivalent:@"c"];
 [edit addItemWithTitle:@"粘贴" action:@selector(paste:) keyEquivalent:@"v"];
 [edit addItemWithTitle:@"全选" action:@selector(selectAll:) keyEquivalent:@"a"];
 NSMenu *play=[[NSMenu alloc]initWithTitle:@"播放"];
 [bar addItemWithTitle:@"播放" action:nil keyEquivalent:@""].submenu=play;
 for(int i=0;i<3;i++){
  NSString *key=[NSString stringWithFormat:@"%C",(unichar)(NSF7FunctionKey+i)];
  NSMenuItem *item=[play addItemWithTitle:@[@"上一首",@"播放或暂停",@"下一首"][i] action:@selector(playbackMenu:) keyEquivalent:key];
  item.keyEquivalentModifierMask=0;item.tag=i;item.target=self;
 }
 NSMenu *display=[[NSMenu alloc]initWithTitle:@"显示"];
 [bar addItemWithTitle:@"显示" action:nil keyEquivalent:@""].submenu=display;
 NSMenuItem *full=[display addItemWithTitle:@"切换全屏" action:@selector(toggleFullScreen:) keyEquivalent:@"f"];
 full.keyEquivalentModifierMask=NSEventModifierFlagCommand|NSEventModifierFlagControl;
 NSMenuItem *pin=[display addItemWithTitle:@"窗口置顶" action:@selector(togglePin:) keyEquivalent:@""];
 pin.target=self;
 NSApp.mainMenu=bar;
 self.window=[[NSWindow alloc]initWithContentRect:[NSWindow contentRectForFrameRect:NSMakeRect(0,0,1210,810) styleMask:15] styleMask:15 backing:NSBackingStoreBuffered defer:NO];
 self.window.releasedWhenClosed=NO;
 self.window.title=@"Lychee";
 self.window.minSize=NSMakeSize(360,480);
 if(!self.testFolder&&[NSUserDefaults.standardUserDefaults boolForKey:@"pin"])[self togglePin:pin];
 [self.window center];
 self.window.backgroundColor=[NSColor colorWithSRGBRed:0.08 green:0.15 blue:0.23 alpha:1];
 NSView *v=self.window.contentView;
 NSImageView *img=[NSImageView imageViewWithImage:NSApp.applicationIconImage];
 img.imageScaling=NSImageScaleProportionallyUpOrDown;
 [img.widthAnchor constraintEqualToConstant:110].active=YES;
 [img.heightAnchor constraintEqualToConstant:110].active=YES;
 NSTextField *title=[NSTextField labelWithString:@"Lychee"];
 title.font=[NSFont boldSystemFontOfSize:34];title.textColor=NSColor.whiteColor;
 self.status=[NSTextField labelWithString:@"请选择包含 01 至 04 四个分类的音乐库文件夹"];
 self.status.textColor=NSColor.whiteColor;
 NSButton *btn=[NSButton buttonWithTitle:@"选择音乐库文件夹…" target:self action:@selector(choose:)];
 btn.controlSize=NSControlSizeLarge;btn.keyEquivalent=@"\r";
 NSStackView *stack=[NSStackView stackViewWithViews:@[img,title,self.status,btn]];
 if(!self.testFolder&&[NSUserDefaults.standardUserDefaults URLForKey:@"lastFolder"]){
  [stack addArrangedSubview:[NSButton buttonWithTitle:@"打开上次的曲库" target:self action:@selector(reopen:)]];
 }
 stack.orientation=NSUserInterfaceLayoutOrientationVertical;stack.spacing=18;
 stack.translatesAutoresizingMaskIntoConstraints=NO;
 [v addSubview:stack];[stack.centerXAnchor constraintEqualToAnchor:v.centerXAnchor].active=YES;
 [stack.centerYAnchor constraintEqualToAnchor:v.centerYAnchor].active=YES;
 [self.window makeKeyAndOrderFront:nil];[NSApp activateIgnoringOtherApps:YES];
 if(!self.testFolder){
  NSURL *last=[NSUserDefaults.standardUserDefaults URLForKey:@"lastFolder"];
  NSURL *docs=[NSFileManager.defaultManager URLsForDirectory:NSDocumentDirectory inDomains:NSUserDomainMask].firstObject;
  NSURL *folder=last?:[docs URLByAppendingPathComponent:@"lizhi音乐库" isDirectory:YES];
  [self tryFolder:folder silent:!last];
 }
 if(self.testFolder){
  dispatch_after(dispatch_time(DISPATCH_TIME_NOW,500*NSEC_PER_MSEC),dispatch_get_main_queue(),^{
   if(!self.window.visible||!btn.window||self.web)exit(1);
   NSLog(@"WINDOW READY");
   if(self.window.frame.size.width!=1210||self.window.frame.size.height!=810||self.window.minSize.width!=360||self.window.minSize.height!=480){NSLog(@"WINDOW SIZE FAIL %@",NSStringFromRect(self.window.frame));exit(5);}
   NSMenu *display=[NSApp.mainMenu itemWithTitle:@"显示"].submenu;
   NSInteger idx=[display indexOfItemWithTitle:@"窗口置顶"];
   if(!display||idx<0||![display itemWithTitle:@"切换全屏"])exit(6);
   [display performActionForItemAtIndex:idx];if(self.window.level!=NSFloatingWindowLevel)exit(7);
   [display performActionForItemAtIndex:idx];if(self.window.level!=NSNormalWindowLevel)exit(8);
   NSLog(@"WINDOW OK");
   [self tryFolder:self.testFolder silent:NO];
  });
  dispatch_after(dispatch_time(DISPATCH_TIME_NOW,15*NSEC_PER_SEC),dispatch_get_main_queue(),^{exit(2);});
 }
}
-(void)reopen:(id)sender{
 NSURL *url=[NSUserDefaults.standardUserDefaults URLForKey:@"lastFolder"];
 if(url)[self load:url];
}
-(void)tryFolder:(NSURL*)folder silent:(BOOL)silent{
 if(!folder.isFileURL)return;
 dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED,0),^{
  BOOL found=[NSFileManager.defaultManager isReadableFileAtPath:folder.path];
  dispatch_async(dispatch_get_main_queue(),^{
   if(self.didChoose||self.web)return;
   if(found)[self load:folder];
   else if(!silent)self.status.stringValue=@"找不到上次的曲库，请重新选择";
  });
 });
}
-(void)choose:(id)sender{
 self.didChoose=YES;
 NSOpenPanel *p=NSOpenPanel.openPanel;p.canChooseFiles=NO;p.canChooseDirectories=YES;
 p.prompt=@"打开音乐库";
 [p beginSheetModalForWindow:self.window completionHandler:^(NSModalResponse r){if(r==NSModalResponseOK)[self load:p.URL];}];
}
-(void)fail:(NSString*)msg{
 [self clean];[self.web removeFromSuperview];self.web=nil;self.status.stringValue=msg;NSLog(@"%@",msg);
}
-(void)load:(NSURL*)folder{
 for(NSString *name in @[@"01 专辑与单曲",@"02 现场",@"03 精选",@"04 补充录音"]){
  BOOL dir=NO;
  if(![NSFileManager.defaultManager fileExistsAtPath:[folder URLByAppendingPathComponent:name].path isDirectory:&dir]||!dir){
   NSString *msg=[NSString stringWithFormat:@"未找到「%@」，请重新选择曲库",name];
   if(self.web&&!self.web.hidden){
    NSAlert *alert=[NSAlert new];alert.messageText=msg;[alert beginSheetModalForWindow:self.window completionHandler:nil];
   }else [self fail:msg];
   return;
  }
 }
 self.status.stringValue=@"正在打开曲库…";
 WKWebViewConfiguration *cfg=[WKWebViewConfiguration new];
 [self setupPreferences:cfg];
 [cfg.userContentController addScriptMessageHandler:self name:@"lycheeState"];
 cfg.preferences.elementFullscreenEnabled=YES;
 cfg.mediaTypesRequiringUserActionForPlayback=WKAudiovisualMediaTypeNone;
 if(self.testFolder)cfg.websiteDataStore=WKWebsiteDataStore.nonPersistentDataStore;
 NSView *v=self.window.contentView;
 [self.web removeFromSuperview];
 self.web=[[WKWebView alloc]initWithFrame:v.bounds configuration:cfg];
 self.web.autoresizingMask=NSViewWidthSizable|NSViewHeightSizable;
 [self.web addObserver:self forKeyPath:@"title" options:NSKeyValueObservingOptionNew context:NULL];
 self.web.navigationDelegate=self;self.web.UIDelegate=self;
 [v addSubview:self.web];self.web.hidden=YES;
 NSString *html=[NSString stringWithContentsOfURL:[NSBundle.mainBundle URLForResource:@"player" withExtension:@"html"] encoding:NSUTF8StringEncoding error:nil];
 [self clean];
 NSURL *tmp=[folder URLByAppendingPathComponent:[NSString stringWithFormat:@".lychee-%@.html",NSUUID.UUID.UUIDString]];
 if(![[html dataUsingEncoding:NSUTF8StringEncoding] writeToURL:tmp options:NSDataWritingWithoutOverwriting error:nil]){
  [self fail:@"无法在此文件夹创建临时播放页面，请选择可写的本地曲库"];return;
 }
 self.page=tmp;
 [self.web loadFileURL:tmp allowingReadAccessToURL:folder];
 dispatch_after(dispatch_time(DISPATCH_TIME_NOW,12*NSEC_PER_SEC),dispatch_get_main_queue(),^{
  if(self.page==tmp&&self.web.hidden)[self fail:@"打开超时，请确认曲库已下载到本机，再重新选择"];
 });
}
-(void)webView:(WKWebView*)web didFinishNavigation:(WKNavigation*)n{
 if(web!=self.web)return;
 if(!self.testFolder&&self.page)[NSUserDefaults.standardUserDefaults setURL:self.page.URLByDeletingLastPathComponent forKey:@"lastFolder"];
 web.hidden=NO;[self.window makeFirstResponder:web];
 if(!self.testFolder)return;
 [web evaluateJavaScript:@"if(favorites.size||recent.length)throw Error('expected a fresh library');audio.muted=true;window.qaKeys=[];for(const id of ['toggle','next','prev'])$(id).addEventListener('click',()=>qaKeys.push(trackIds[current]));window.err='';audio.play().catch(e=>window.err=String(e));$('browse').click();$('tabs').children[1].click();let ok=library.open;$('tabs').children[0].click();ok" completionHandler:^(id result,NSError*e){
  NSLog(@"tabs %@ %@",result,e);if(![result boolValue])exit(3);
 }];
 dispatch_after(dispatch_time(DISPATCH_TIME_NOW,3*NSEC_PER_SEC),dispatch_get_main_queue(),^{
 [web evaluateJavaScript:@"[audio.currentTime,audio.error?.message||'',audio.src,$('cover').naturalWidth,data.length,audio.readyState,audio.paused,audio.duration,window.err,audio.networkState,$('back').naturalWidth,document.querySelector('#list img').naturalWidth,$('cover').src.startsWith('data:image/svg')]" completionHandler:^(id r,NSError*e){
 if(e)NSLog(@"%@",e);if([r[0] doubleValue]>0&&[r[3] integerValue]>0&&[r[4] integerValue]==545&&[r[10] integerValue]>0&&[r[11] integerValue]>0&&![r[12] boolValue]){NSLog(@"PLAYBACK OK");
 if(!self.connected||![self.window.title containsString:@"天空之城"])exit(9);
 for(int i=0;i<4;i++){
  int idx=(int[]){1,2,0,1}[i];
  NSString *key=[NSString stringWithFormat:@"%C",(unichar)(NSF7FunctionKey+idx)];
  NSEvent *event=[NSEvent keyEventWithType:NSEventTypeKeyDown location:NSZeroPoint modifierFlags:NSEventModifierFlagFunction timestamp:0 windowNumber:self.window.windowNumber context:nil characters:key charactersIgnoringModifiers:key isARepeat:NO keyCode:(unsigned short[]){98,100,101}[idx]];
  if(![NSApp.mainMenu performKeyEquivalent:event]){NSLog(@"F%d not handled",idx+7);exit(10);}
 }
 [web evaluateJavaScript:@"[trackIds[current],window.qaKeys]" completionHandler:^(id x,NSError*err){
  
  if([x[0] intValue]!=33||![x[1] isEqual:@[@33,@34,@33,@33]])exit(11);
  NSLog(@"KEYS OK");
  [web evaluateJavaScript:@"library.close();load(localIndex.get(140));true" completionHandler:nil];
  dispatch_after(dispatch_time(DISPATCH_TIME_NOW,2*NSEC_PER_SEC),dispatch_get_main_queue(),^{
   [web evaluateJavaScript:@"trackIds[current]===140 && audio.currentTime>0 && !audio.paused && !audio.error" completionHandler:^(id ok,NSError *err){
    if(![ok boolValue]){NSLog(@"TRACK SWITCH FAILED");[self clean];exit(12);}
    NSLog(@"TRACK SWITCH OK");
    [web evaluateJavaScript:@"audio.src='missing-test-track.mp3';start();true" completionHandler:nil];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,NSEC_PER_SEC),dispatch_get_main_queue(),^{
     [web evaluateJavaScript:@"audio.paused && $('toggle').getAttribute('aria-label')==='播放' && $('meta').textContent.includes('播放失败')" completionHandler:^(id stopped,NSError *error){
      [self clean];if(![stopped boolValue])exit(13);NSLog(@"ERROR STATE OK");exit(0);
     }];
    });
   }];
  });
 }];return;}exit(4);
 }];
 });
}
-(void)webView:(WKWebView*)w didFailProvisionalNavigation:(WKNavigation*)n withError:(NSError*)e{if(self.web==w&&self.web.hidden)[self fail:e.localizedDescription];}
-(void)webView:(WKWebView*)w didFailNavigation:(WKNavigation*)n withError:(NSError*)e{if(self.web==w&&self.web.hidden)[self fail:e.localizedDescription];}
-(void)webViewWebContentProcessDidTerminate:(WKWebView*)w{if(self.web==w)[self fail:@"播放器意外退出，请重新选择曲库"];}
-(void)webView:(WKWebView*)w decidePolicyForNavigationAction:(WKNavigationAction*)a decisionHandler:(void (^)(WKNavigationActionPolicy))handler{
 if(a.shouldPerformDownload)handler(WKNavigationActionPolicyDownload);
 else handler(self.page&&[a.request.URL isEqual:self.page] ? WKNavigationActionPolicyAllow : WKNavigationActionPolicyCancel);
}
-(void)webView:(WKWebView*)w navigationAction:(WKNavigationAction*)a didBecomeDownload:(WKDownload*)d{d.delegate=self;}
-(void)download:(WKDownload*)d decideDestinationUsingResponse:(NSURLResponse*)r suggestedFilename:(NSString*)name completionHandler:(void (^)(NSURL*))done{
 NSSavePanel *p=NSSavePanel.savePanel;p.nameFieldStringValue=name;
 [p beginSheetModalForWindow:self.window completionHandler:^(NSModalResponse res){done(res==NSModalResponseOK?p.URL:nil);}];
}
-(void)webView:(WKWebView*)w runOpenPanelWithParameters:(WKOpenPanelParameters*)params initiatedByFrame:(WKFrameInfo*)frame completionHandler:(void (^)(NSArray<NSURL*>*))done{
 NSOpenPanel *p=NSOpenPanel.openPanel;
 [p beginSheetModalForWindow:self.window completionHandler:^(NSModalResponse res){done(res==NSModalResponseOK?p.URLs:nil);}];
}
@end
int main(int argc,char**argv){@autoreleasepool{
 [NSApplication sharedApplication];[NSApp setActivationPolicy:NSApplicationActivationPolicyRegular];
 __attribute__((objc_precise_lifetime)) Player *p=[Player new];
 if(argc==3&&!strcmp(argv[1],"--verify-library"))p.testFolder=[NSURL fileURLWithPath:@(argv[2]) isDirectory:YES];
 NSApp.delegate=p;[NSApp run];return 0;
}}
