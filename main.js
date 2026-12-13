const {app, BrowserWindow, dialog, Menu} = require('electron');
const fs = require('node:fs');
const path = require('node:path');
const {pathToFileURL} = require('node:url');
const mac = process.platform === 'darwin';
app.setName('Lychee');
app.commandLine.appendSwitch('enable-features','HardwareMediaKeyHandling,MediaSessionService');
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
function openLibrary(root){
  win.loadFile(path.join(__dirname,'player.html'),{query:{library:pathToFileURL(root+path.sep).href}});
}
async function launch(){
  win=new BrowserWindow({width:1210,height:810,minWidth:360,minHeight:480,
    backgroundColor:'#211923',icon:path.join(__dirname,'icon.png'),
    webPreferences:{sandbox:true,contextIsolation:true,nodeIntegration:false}});
  win.webContents.setWindowOpenHandler(()=>({action:'deny'}));
  const setup=path.join(__dirname,'setup.html');
  let choosing=false;
  async function selectLibrary(){
    if(!win||choosing)return;
    choosing=true;
    try{
      const {canceled,filePaths}=await dialog.showOpenDialog(win,{title:'选择音乐库文件夹',properties:['openDirectory']});
      if(canceled||!win)return;
      const dir=filePaths[0];
      if(!valid(dir)){
        await dialog.showMessageBox(win,{message:'请选择同时包含「01 专辑与单曲」「02 现场」「03 精选」「04 补充录音」的文件夹。'});
        return;
      }
      openLibrary(dir);
      await fs.promises.mkdir(path.dirname(prefs),{recursive:true});
      await fs.promises.writeFile(prefs,dir);
    }catch(error){
      if(win)dialog.showMessageBox(win,{message:'无法选择或保存曲库位置',detail:error.message});
    }finally{choosing=false}
  }
  win.webContents.on('will-navigate',(event,url)=>{
    event.preventDefault();
    if(win&&win.webContents.getURL()===pathToFileURL(setup).href&&url===pathToFileURL(path.join(__dirname,'choose')).href)selectLibrary();
  });
  win.webContents.session.setPermissionRequestHandler((contents,permission,callback)=>callback(false));
  win.on('closed',()=>{win=null});
  const play=(id)=>win.webContents.executeJavaScript("document.getElementById("+JSON.stringify(id)+")?.click()").catch(console.warn);
  const menu=[
    {label:'播放',submenu:[
      {label:'上一首',accelerator:'F7',click:()=>play('prev')},
      {label:'播放或暂停',accelerator:'F8',click:()=>play('toggle')},
      {label:'下一首',accelerator:'F9',click:()=>play('next')}]},
    {label:'曲库',submenu:[
      {label:'选择音乐文件夹…',accelerator:'CmdOrCtrl+O',click:selectLibrary},
      {label:'关闭窗口',role:'close'}]},
    {label:'编辑',submenu:[{label:'撤销',role:'undo'},{label:'剪切',role:'cut'},{label:'拷贝',role:'copy'},{label:'粘贴',role:'paste'},{label:'全选',role:'selectAll'}]},
    {label:'显示',submenu:[{label:'切换全屏',role:'togglefullscreen'},{label:'窗口置顶',type:'checkbox',click:item=>win.setAlwaysOnTop(item.checked)}]}
  ];
  if(mac)menu.unshift({label:'Lychee',submenu:[{label:'关于Lychee',role:'about'},{label:'隐藏',role:'hide'},{label:'退出',role:'quit'}]});
  Menu.setApplicationMenu(Menu.buildFromTemplate(menu));
  await win.loadFile(setup);
  if(!win)return;
  try{
    const root=locate();
    if(root&&!choosing)openLibrary(root);
  }catch(error){console.warn('无法读取曲库位置',error.message)}
}
if(!app.requestSingleInstanceLock())app.quit();
else {
  app.on('second-instance',()=>{if(win){win.restore();win.focus()}});
  app.whenReady().then(launch);
  app.on('window-all-closed',()=>app.quit());
}
