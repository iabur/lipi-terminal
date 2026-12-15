#import <Cocoa/Cocoa.h>
#import <WebKit/WebKit.h>
#import <util.h>
#import <fcntl.h>
#import <poll.h>
#import <stdatomic.h>
#import <sys/ioctl.h>
@interface Shell:NSObject<WKScriptMessageHandler,WKNavigationDelegate,NSWindowDelegate>
@end
@implementation Shell {
 NSWindow *win; WKWebView *view; int fd; pid_t pid; dispatch_queue_t input; atomic_bool closing;
}
-(void)open {
 fd=-1; input=dispatch_queue_create("input",0);
 WKWebViewConfiguration *cfg=[WKWebViewConfiguration new];
 NSFont *font=[NSFont fontWithName:@"MesloLGS-NF-Regular" size:18];
 NSString *settings=[NSString stringWithFormat:@"window.lipiPoints=%g;",font ? font.pointSize : 18.0];
 [cfg.userContentController addUserScript:[[WKUserScript alloc]initWithSource:settings injectionTime:WKUserScriptInjectionTimeAtDocumentStart forMainFrameOnly:YES]];
 [cfg.userContentController addScriptMessageHandler:self name:@"pty"];
 win=[[NSWindow alloc]initWithContentRect:NSMakeRect(0,0,980,600) styleMask:15 backing:NSBackingStoreBuffered defer:NO];
 win.releasedWhenClosed=NO;win.delegate=self;win.title=@"Lipi Terminal — zsh";
 view=[[WKWebView alloc]initWithFrame:win.contentView.bounds configuration:cfg];
 view.navigationDelegate=self;win.contentView=view;
 NSURL *url=[NSBundle.mainBundle URLForResource:@"index" withExtension:@"html"];
 [view loadFileURL:url allowingReadAccessToURL:url.URLByDeletingLastPathComponent];
 [win center];[win makeKeyAndOrderFront:nil];[win makeFirstResponder:view];
}
-(void)webView:(WKWebView*)v decidePolicyForNavigationAction:(WKNavigationAction*)a decisionHandler:(void(^)(WKNavigationActionPolicy))cb {
 cb([a.request.URL isEqual:[NSBundle.mainBundle URLForResource:@"index" withExtension:@"html"]]?WKNavigationActionPolicyAllow:WKNavigationActionPolicyCancel);
}
-(void)userContentController:(WKUserContentController*)u didReceiveScriptMessage:(WKScriptMessage*)m {
 if(closing || !m.frameInfo.mainFrame)return;
 id b=m.body;
 if([b isKindOfClass:NSArray.class] && [b count]==2){
 struct winsize size={ [b[1] intValue],[b[0] intValue],0,0 };
 if(pid>0){ioctl(fd,TIOCSWINSZ,&size);return;}
 pid=forkpty(&fd,NULL,NULL,&size);
 if(pid==0){execl("/bin/zsh","-zsh",NULL);_exit(1);}
 if(pid<0){NSBeep();return;}
 fcntl(fd,F_SETFD,FD_CLOEXEC);
 const pid_t child=pid;
 const int master=fd;
 // The shell can exit before a background process releases the slave PTY.
 dispatch_async(dispatch_get_global_queue(0,0),^{
   pid_t result;
   do {result=waitpid(child,NULL,0);} while(result<0 && errno==EINTR);
   dispatch_async(dispatch_get_main_queue(),^{
     self->pid=0;
     if(!self->closing)[self->win close];
   });
 });
 dispatch_async(dispatch_get_global_queue(0,0),^{
   char buf[16384];
   struct pollfd p={master,POLLIN,0};
   while(!self->closing){
     int ready=poll(&p,1,250);
     if(!ready || (ready<0 && errno==EINTR))continue;
     if(ready<0 || self->closing)break;
     ssize_t n=read(master,buf,sizeof buf);
     if(n<0 && errno==EINTR)continue;
     if(n<=0)break;
     NSString *s=[[NSData dataWithBytes:buf length:n] base64EncodedStringWithOptions:0];
     dispatch_sync(dispatch_get_main_queue(),^{
       if(!self->closing)[self->view evaluateJavaScript:[NSString stringWithFormat:@"output('%@')",s] completionHandler:nil];
     });
   }
   dispatch_async(self->input,^{close(master);});
 });
 }else if([b isKindOfClass:NSString.class]&&pid>0){
 NSData *d=[b dataUsingEncoding:NSUTF8StringEncoding];
 dispatch_async(input,^{size_t i=0;while(!self->closing && i<d.length){ssize_t n=write(self->fd,(const char*)d.bytes+i,d.length-i);if(n<=0)break;i+=n;}});
 }
}
-(BOOL)busy {
 if(closing || pid<=0)return NO;
 pid_t group=tcgetpgrp(fd);
 return group!=pid;
}
-(BOOL)windowShouldClose:(id)sender{
 if(!self.busy)return YES;
 NSAlert *a=[NSAlert new];a.messageText=@"Close this window and stop its running command?";
 [a addButtonWithTitle:@"Cancel"];[a addButtonWithTitle:@"Close"];
 return [a runModal]==NSAlertSecondButtonReturn;
}
-(void)stopShell {
 if(atomic_exchange(&closing,true))return;
 if(pid>0){
   pid_t group=tcgetpgrp(fd);
   if(group>1 && group!=pid && group!=getpgrp())kill(-group,SIGHUP);
   kill(pid,SIGHUP);
 }
 [view.configuration.userContentController removeScriptMessageHandlerForName:@"pty"];
}
-(void)windowWillClose:(NSNotification*)note{
 [self stopShell];
}
@end
@interface App:NSObject<NSApplicationDelegate>
@end
@implementation App
-(NSApplicationTerminateReply)applicationShouldTerminate:(NSApplication*)app {
 for(NSWindow *w in app.windows){
   Shell *shell=(Shell *)w.delegate;
   if([shell isKindOfClass:Shell.class] && shell.busy){
     NSAlert *a=[NSAlert new];
     a.messageText=@"Quit Lipi Terminal and stop running commands in all windows?";
     [a addButtonWithTitle:@"Cancel"];[a addButtonWithTitle:@"Quit"];
     if([a runModal]!=NSAlertSecondButtonReturn)return NSTerminateCancel;
     break;
   }
 }
 return NSTerminateNow;
}
-(void)applicationWillTerminate:(NSNotification*)note{
 for(NSWindow *w in NSApp.windows){
   Shell *shell=(Shell *)w.delegate;
   if([shell isKindOfClass:Shell.class])[shell stopShell];
 }
}
-(void)newWindow:(id)sender{[[Shell new]open];}
-(BOOL)applicationShouldTerminateAfterLastWindowClosed:(NSApplication*)a{return YES;}
@end
int main(){@autoreleasepool{
 chdir(NSHomeDirectory().fileSystemRepresentation);
 setenv("TERM","xterm-256color",1);setenv("LANG","en_US.UTF-8",1);setenv("TERM_PROGRAM","LipiTerminal",1);
 NSApplication *app=NSApplication.sharedApplication;static App *delegate;delegate=[App new];app.delegate=delegate;
 [app setActivationPolicy:NSApplicationActivationPolicyRegular];
 NSMenu *bar=[NSMenu new];app.mainMenu=bar;
 for(NSString *name in @[@"Lipi Terminal",@"Edit"]){
 NSMenu *menu=[[NSMenu alloc]initWithTitle:name];[bar addItemWithTitle:name action:nil keyEquivalent:@""].submenu=menu;
 if([name isEqual:@"Edit"]){
 [menu addItemWithTitle:@"Copy" action:@selector(copy:) keyEquivalent:@"c"];
 [menu addItemWithTitle:@"Paste" action:@selector(paste:) keyEquivalent:@"v"];
 }else{
 [menu addItemWithTitle:@"New Window" action:@selector(newWindow:) keyEquivalent:@"n"].target=delegate;
 [menu addItemWithTitle:@"Close Window" action:@selector(performClose:) keyEquivalent:@"w"];
 [menu addItemWithTitle:@"Quit Lipi Terminal" action:@selector(terminate:) keyEquivalent:@"q"].target=app;
 }}
 [delegate newWindow:nil];[app activate];[app run];}return 0;}
