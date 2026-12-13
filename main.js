const {app, BrowserWindow, dialog, Menu} = require('electron');
const fs = require('node:fs');
const path = require('node:path');
const {pathToFileURL} = require('node:url');
const mac = process.platform === 'darwin';
app.setName('Lychee');
if(mac)app.commandLine.appendSwitch('enable-features','HardwareMediaKeyHandling,MediaSessionService');
const oldProfile=['李志音乐库','lizhi']
  .map(name=>path.join(app.getPath('appData'),name))
  .find(folder=>fs.existsSync(path.join(folder,'Local Storage')));
if(!app.commandLine.hasSwitch('user-data-dir') && oldProfile){
  app.setPath('userData',oldProfile);
  app.setPath('sessionData',oldProfile);
}
const prefs = path.join(app.getPath('userData'), 'library-location.txt');
let win;
function valid(dir) {
  return dir && ['01 专辑与单曲','02 现场','03 精选','04 补充录音'].every(name=>fs.existsSync(path.join(dir,name)));
}
function locate(){
  const exe = path.dirname(process.execPath);
  const previous = fs.existsSync(prefs) ? fs.readFileSync(prefs,'utf8') : '';
  return [process.env.LIZHI_LIBRARY_DIR,previous,exe,path.dirname(exe),path.join(exe,'lizhi音乐库'),path.join(app.getPath('documents'),'lizhi音乐库')].find(valid);
}
function choose(){
  while(true){
    const result=dialog.showOpenDialogSync({title:'选择包含四个音乐分类的 lizhi音乐库 文件夹',properties:['openDirectory']});
    if(!result)return;
    if(valid(result[0])){
      fs.mkdirSync(path.dirname(prefs),{recursive:true});
      fs.writeFileSync(prefs,result[0]);
      return result[0];
    }
    dialog.showMessageBoxSync({message:'请选择同时包含「01 专辑与单曲」「02 现场」「03 精选」「04 补充录音」的文件夹。'});
  }
}
function openLibrary(root){
  win.loadFile(path.join(__dirname,'player.html'),{query:{library:pathToFileURL(root+path.sep).href}});
}
function launch(){
  const root=locate()||choose();
  if(!root){app.quit();return}
  win=new BrowserWindow({width:1210,height:810,minWidth:360,minHeight:480,
    backgroundColor:'#211923',icon:path.join(__dirname,'icon.png'),
    webPreferences:{sandbox:true,contextIsolation:true,nodeIntegration:false}});
  win.webContents.setWindowOpenHandler(()=>({action:'deny'}));
  win.webContents.on('will-navigate',event=>event.preventDefault());
  win.webContents.session.setPermissionRequestHandler((contents,permission,callback)=>callback(false));
  win.on('closed',()=>{win=null});
  const menu=[
    {label:'曲库',submenu:[
      {label:'选择音乐文件夹…',accelerator:'CmdOrCtrl+O',click:()=>{const dir=choose();if(dir)openLibrary(dir)}},
      {label:'关闭窗口',role:'close'}]},
    {label:'编辑',submenu:[{label:'撤销',role:'undo'},{label:'剪切',role:'cut'},{label:'拷贝',role:'copy'},{label:'粘贴',role:'paste'},{label:'全选',role:'selectAll'}]},
    {label:'显示',submenu:[{label:'切换全屏',role:'togglefullscreen'},{label:'窗口置顶',type:'checkbox',click:item=>win.setAlwaysOnTop(item.checked)}]}
  ];
  if(mac)menu.unshift({label:'Lychee',submenu:[{label:'关于Lychee',role:'about'},{label:'隐藏',role:'hide'},{label:'退出',role:'quit'}]});
  Menu.setApplicationMenu(Menu.buildFromTemplate(menu));
  openLibrary(root);
}
if(!app.requestSingleInstanceLock())app.quit();
else {
  app.on('second-instance',()=>{if(win){win.restore();win.focus()}});
  app.whenReady().then(launch);
  app.on('window-all-closed',()=>app.quit());
}
