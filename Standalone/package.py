from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED
from subprocess import run
import plistlib,shutil,os,sys,struct
src=Path(sys.argv[1])
assets=src/'Resources'/'Assets.xcassets'
identifier='com.carstudio.personal.r1511213070'
app=Path('Payload/CarStudio.app')
ext=app/'PlugIns'/'CarStudioLocate.appex'
ext.mkdir(parents=True,exist_ok=True)
base=dict(CFBundleDevelopmentRegion='en',CFBundleInfoDictionaryVersion='6.0',
          CFBundleShortVersionString='1.0', CFBundleVersion='1',MinimumOSVersion='17.0',
          CFBundleSupportedPlatforms=['iPhoneOS'],UIDeviceFamily=[1],DTPlatformName='iphoneos')
appinfo=plistlib.loads((src/'Config'/'Info.plist').read_bytes())
appinfo.pop('YouTubeKey',None)
appinfo.pop('NSAppleMusicUsageDescription',None)
appinfo.pop('UIBackgroundModes',None)
appinfo.update(base,CFBundleExecutable='CarStudio',CFBundleName='CarStudio',
               CFBundleIdentifier=identifier,CFBundlePackageType='APPL',UIRequiredDeviceCapabilities=['arm64'],
               NSLocationWhenInUseUsageDescription='Show your position on the map and check that you are stationary before opening the parked dashboard.',
               CFBundleIcons={'CFBundlePrimaryIcon':dict(CFBundleIconFiles=['AppIcon60x60'],UIPrerenderedIcon=False)},
               CFBundleIconFiles=['AppIcon60x60'],UIUserInterfaceStyle='Dark',
               UIApplicationSceneManifest=dict(UIApplicationSupportsMultipleScenes=False,UISceneConfigurations={
                'UIWindowSceneSessionRoleApplication':[dict(UISceneConfigurationName='Car Studio',UISceneClassName='UIWindowScene',UISceneDelegateClassName='StudioScene')]}))
extension=dict(base,CFBundleExecutable='CarStudioLocate',CFBundleName='CarStudioLocate',
               CFBundleDisplayName='Find in Car Studio', CFBundlePackageType='XPC!',
               CFBundleIdentifier=identifier+'.Locate',NSExtension=dict(NSExtensionPointIdentifier='com.apple.ui-services',
                NSExtensionPrincipalClass='FindAddress',NSExtensionAttributes=dict(
                NSExtensionActivationRule={'NSExtensionActivationSupportsText':True})))
for folder,info in [(app,appinfo),(ext,extension)]:
 (folder/'Info.plist').write_bytes(plistlib.dumps(info,fmt=plistlib.FMT_BINARY))
 name=info['CFBundleExecutable']
 shutil.copyfile(name,folder/name)
 (folder/name).chmod(0o755)
(app/'PkgInfo').write_bytes(b'APPL????')
shutil.copyfile(assets/'Mark.imageset/Mark.png', app/'Mark.png')
for size,scale in [(120,2),(180,3)]:
 dest=app/f'AppIcon60x60@{scale}x.png'
 origin=assets/'AppIcon.appiconset/Icon.png'
 if sys.platform=='darwin':run(['sips','-z',str(size),str(size),origin,'--out',dest],check=True)
 else:run(['convert',origin,'-resize',f'{size}x{size}','-alpha','off','-strip','PNG24:'+str(dest)],check=True)
with ZipFile('CarStudio.ipa','w',compression=ZIP_DEFLATED,compresslevel=9) as z:
 for path in sorted(app.rglob('*')):
  if path.is_file():z.write(path)
with ZipFile('CarStudio.ipa') as z:
 assert z.testzip() is None
 assert len(z.namelist())==8
 for folder in [app,ext]:
  d=plistlib.loads(z.read(str(folder/'Info.plist')))
  file=str(folder/d['CFBundleExecutable'])
  assert z.getinfo(file).external_attr>>16 & 0o111 == 0o111
  data=z.read(file)
  magic,cpu,_,kind,ncmds,_,flags,_=struct.unpack_from('<8I',data)
  assert (magic,cpu,kind)==(0xfeedfacf,0x0100000c,2)
  assert flags&1 and flags&0x200000
  off=32
  cmds={}
  for i in range(ncmds):
   cmd,size=struct.unpack_from('<II',data,off)
   cmds[cmd]=data[off:off+size];off+=size
  assert 0x1d not in cmds
  assert struct.unpack_from('<II',cmds[0x32],8)==(2,17<<16)
  pos=struct.unpack_from('<Q',cmds[0x80000028],8)[0]
  assert pos>off and pos<len(data) and any(data[pos:pos+4])
  assert b'/usr/lib/dyld' in data
  if folder==ext:assert b'_NSExtensionMain' in data and b'FindAddress' in data
  else:assert all(k in data for k in [b'StudioScene',b'_UIApplicationMain',b'music.youtube.com',b'WKWebView',b'MKMapView',b'AVAudioPlayer'])
  print(file,'verified arm64 iOS 17.0 unsigned',len(data),'bytes')
