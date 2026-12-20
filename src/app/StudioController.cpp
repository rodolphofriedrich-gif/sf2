#include "StudioController.h"
#include <fluidsynth.h>
#include <QDir>
#include <QFileDialog>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QStandardPaths>
#include <QFile>
#include <algorithm>
#include <cmath>
#include <iterator>

StudioController::StudioController(QObject *parent):QObject(parent){
 for(int i=0;i<16;++i){m_volumes[i]=0.8;m_mutes[i]=false;m_solos[i]=false;m_programs[i]=0;}
}
StudioController::~StudioController(){stopEngine();}
void StudioController::setStatus(const QString &s){if(m_status==s)return;m_status=s;emit statusChanged();}
void StudioController::startEngine(){
 if(m_synth){setStatus("Motor já está ativo");return;}
 m_settings=new_fluid_settings();
 if(!m_settings){setStatus("Falha ao criar configurações FluidSynth");return;}
 fluid_settings_setnum(m_settings,"synth.sample-rate",44100.0);
 fluid_settings_setint(m_settings,"synth.polyphony",256);
 fluid_settings_setnum(m_settings,"synth.gain",0.7);
 m_synth=new_fluid_synth(m_settings);
 if(!m_synth){delete_fluid_settings(m_settings);m_settings=nullptr;setStatus("Falha ao criar sintetizador");emit engineRunningChanged();return;}
 m_audio=new_fluid_audio_driver(m_settings,m_synth);
 if(!m_audio){delete_fluid_synth(m_synth);m_synth=nullptr;delete_fluid_settings(m_settings);m_settings=nullptr;setStatus("Não foi possível abrir o backend de áudio padrão");emit engineRunningChanged();return;}
 fluid_synth_set_reverb_on(m_synth,-1,m_reverb?1:0);
 fluid_synth_set_chorus_on(m_synth,-1,m_chorus?1:0);
 setStatus("Motor ativo · FluidSynth "+QString::fromLatin1(fluid_version_str()));emit engineRunningChanged();
}
void StudioController::stopEngine(){
 if(m_audio){delete_fluid_audio_driver(m_audio);m_audio=nullptr;}
 if(m_synth){delete_fluid_synth(m_synth);m_synth=nullptr;}
 if(m_settings){delete_fluid_settings(m_settings);m_settings=nullptr;}
 setStatus("Motor parado");emit engineRunningChanged();
}
void StudioController::chooseSoundFont(){
 const QString p=QFileDialog::getOpenFileName(nullptr,"Selecionar SoundFont",QDir::homePath(),"SoundFonts (*.sf2 *.sf3);;Todos os arquivos (*)");
 if(!p.isEmpty())loadSoundFont(p);
}
bool StudioController::loadSoundFont(const QString &path){
 if(!m_synth)startEngine();if(!m_synth)return false;
 QFileInfo fi(path);if(!fi.exists()||!fi.isFile()){setStatus("Arquivo SoundFont não encontrado");return false;}
 int id=fluid_synth_sfload(m_synth,path.toUtf8().constData(),1);
 if(id<0){setStatus("Não foi possível carregar o SoundFont");return false;}
 m_soundFontId=id;m_activeSoundFont=fi.fileName();if(!m_soundFonts.contains(m_activeSoundFont))m_soundFonts.append(m_activeSoundFont);
 refreshPresets();emit soundFontsChanged();setStatus("SoundFont carregado: "+m_activeSoundFont);return true;
}
void StudioController::refreshPresets(){
 m_presets.clear();
 if(m_synth&&m_soundFontId>=0){fluid_sfont_t *sf=fluid_synth_get_sfont_by_id(m_synth,m_soundFontId);if(sf){
  fluid_sfont_iteration_start(sf);fluid_preset_t *p=nullptr;
  while((p=fluid_sfont_iteration_next(sf))!=nullptr)m_presets.append(QString("%1 · Banco %2 · Programa %3").arg(QString::fromUtf8(fluid_preset_get_name(p))).arg(fluid_preset_get_banknum(p)).arg(fluid_preset_get_num(p)));
 }}
 emit presetsChanged();
}
void StudioController::selectPreset(int ch,int idx){
 if(!m_synth||ch<0||ch>15||idx<0||idx>=m_presets.size())return;
 fluid_sfont_t *sf=fluid_synth_get_sfont_by_id(m_synth,m_soundFontId);if(!sf)return;
 fluid_sfont_iteration_start(sf);fluid_preset_t *p=nullptr;int n=0;
 while((p=fluid_sfont_iteration_next(sf))!=nullptr){if(n++==idx){
  fluid_synth_program_select(m_synth,ch,m_soundFontId,fluid_preset_get_banknum(p),fluid_preset_get_num(p));
  m_programs[ch]=idx;setStatus("Preset aplicado ao canal "+QString::number(ch+1));return;
 }}
}
void StudioController::setChannelVolume(int ch,double value){
 if(ch<0||ch>15)return;\n m_volumes[ch]=std::clamp(value,0.0,1.0);\n if(!m_synth)return;
 const bool solo=std::any_of(std::begin(m_solos),std::end(m_solos),[](bool v){return v;});
 const double gain=(m_mutes[ch]||(solo&&!m_solos[ch]))?0.0:m_volumes[ch];
 fluid_synth_cc(m_synth,ch,7,static_cast<int>(std::lround(gain*127.0)));
}
void StudioController::setChannelMute(int ch,bool v){if(ch<0||ch>15)return;m_mutes[ch]=v;for(int i=0;i<16;++i)setChannelVolume(i,m_volumes[i]);}
void StudioController::setChannelSolo(int ch,bool v){if(ch<0||ch>15)return;m_solos[ch]=v;for(int i=0;i<16;++i)setChannelVolume(i,m_volumes[i]);}
void StudioController::setEffects(bool r,bool c){m_reverb=r;m_chorus=c;if(m_synth){fluid_synth_set_reverb_on(m_synth,-1,r?1:0);fluid_synth_set_chorus_on(m_synth,-1,c?1:0);}emit effectsChanged();}
QString StudioController::scenesDirectory()const{return QStandardPaths::writableLocation(QStandardPaths::AppDataLocation)+"/scenes";}
QStringList StudioController::scenes()const{QDir d(scenesDirectory());QStringList l;for(const QString &f:d.entryList({"*.json"},QDir::Files))l<<QFileInfo(f).completeBaseName();return l;}
QJsonObject StudioController::captureScene()const{
 QJsonObject o;o["soundFont"]=m_activeSoundFont;o["reverb"]=m_reverb;o["chorus"]=m_chorus;
 QJsonArray v,m,s,p;for(int i=0;i<16;++i){v.append(m_volumes[i]);m.append(m_mutes[i]);s.append(m_solos[i]);p.append(m_programs[i]);}
 o["volumes"]=v;o["mutes"]=m;o["solos"]=s;o["programs"]=p;return o;
}
void StudioController::saveScene(const QString &name){
 QString n=name.trimmed();if(n.isEmpty()){setStatus("Informe o nome da cena");return;}
 if(n.contains('/')||n.contains('\\')){setStatus("Nome de cena inválido");return;}
 QDir().mkpath(scenesDirectory());QFile f(scenesDirectory()+"/"+n+".json");
 if(!f.open(QIODevice::WriteOnly)){setStatus("Falha ao salvar cena");return;}
 f.write(QJsonDocument(captureScene()).toJson(QJsonDocument::Indented));f.close();emit scenesChanged();setStatus("Cena salva: "+n);
}
void StudioController::applyScene(const QJsonObject &o){
 setEffects(o["reverb"].toBool(true),o["chorus"].toBool(true));
 auto v=o["volumes"].toArray(),m=o["mutes"].toArray(),s=o["solos"].toArray(),p=o["programs"].toArray();
 for(int i=0;i<16;++i){if(i<v.size())m_volumes[i]=std::clamp(v[i].toDouble(0.8),0.0,1.0);if(i<m.size())m_mutes[i]=m[i].toBool();if(i<s.size())m_solos[i]=s[i].toBool();if(i<p.size())m_programs[i]=p[i].toInt();}
 for(int i=0;i<16;++i)setChannelVolume(i,m_volumes[i]);
}
void StudioController::loadScene(const QString &name){
 QFile f(scenesDirectory()+"/"+QFileInfo(name).completeBaseName()+".json");if(!f.open(QIODevice::ReadOnly)){setStatus("Cena não encontrada");return;}
 QJsonParseError e;auto d=QJsonDocument::fromJson(f.readAll(),&e);if(e.error!=QJsonParseError::NoError||!d.isObject()){setStatus("Cena inválida");return;}
 applyScene(d.object());setStatus("Cena carregada: "+name);
}
void StudioController::deleteScene(const QString &name){QFile::remove(scenesDirectory()+"/"+QFileInfo(name).completeBaseName()+".json");emit scenesChanged();setStatus("Cena removida: "+name);}
QStringList StudioController::midiInputs()const{return {"Entrada MIDI física ainda não integrada nesta versão."};}
