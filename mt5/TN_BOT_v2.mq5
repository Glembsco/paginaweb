//+------------------------------------------------------------------+
//|                                                    TN_BOT_v2.mq5 |
//|        Patrón TN (3 velas) + filtro CRT + sesión de Nueva York    |
//|        Diseñado para XAUUSD M5 en cuentas de prop firm            |
//+------------------------------------------------------------------+
#property copyright   "Edgar - Estrategia TN"
#property version     "2.00"
#property description "TN: verde-roja-verde = compra | roja-verde-roja = venta."
#property description "Orden LIMIT en la punta de la vela media; SL adjunto en su extremo opuesto."
#property description "Filtro CRT, sesión NY con horario de verano, parcial + Break Even, logs para VPS."

#include <Trade\Trade.mqh>

#define TN_VERSION "2.00"

//+------------------------------------------------------------------+
//| Enumeraciones                                                     |
//+------------------------------------------------------------------+
enum ENUM_TN_LOT
  {
   TNLOT_FIJO   = 0, // Lote fijo
   TNLOT_DINERO = 1, // Riesgo fijo en dinero por operación
   TNLOT_PCT    = 2  // Riesgo en % del balance
  };

enum ENUM_TN_DST
  {
   TNDST_USA     = 0, // Cambia con EE. UU. (Vantage/XM: GMT+2 invierno, GMT+3 verano)
   TNDST_EUROPA  = 1, // Cambia con Europa
   TNDST_NINGUNO = 2  // El servidor no cambia de horario
  };

enum ENUM_TN_OFFSET
  {
   TNOFF_MANUAL = 0, // Manual (funciona en backtest y en vivo)
   TNOFF_AUTO   = 1  // Automático (solo en vivo; en backtest usa el manual)
  };

enum ENUM_TN_CRTREF
  {
   TNCRT_VELA_MEDIA = 0, // Desde la entrada, X% del rango de la vela media
   TNCRT_VELA_1     = 1  // X% del rango de la vela 1 (vela CRT), desde el extremo barrido
  };

enum ENUM_TN_LOG
  {
   TNLOG_ERRORES = 0, // Solo errores y avisos
   TNLOG_NORMAL  = 1, // Normal (recomendado en VPS)
   TNLOG_DETALLE = 2  // Detalle (diagnóstico)
  };

enum ENUM_TN_OP
  {
   TNOP_BUYLIMIT = 0,
   TNOP_SELLLIMIT,
   TNOP_DELETE,
   TNOP_MODIFY,
   TNOP_CLOSEPART
  };

//+------------------------------------------------------------------+
//| Parámetros                                                        |
//+------------------------------------------------------------------+
input group "=== General ==="
input long            InpMagic             = 150200;     // Número mágico
input string          InpComment           = "TN";       // Comentario de las órdenes
input ENUM_TIMEFRAMES InpTF                = PERIOD_M5;  // Temporalidad del patrón
input bool            InpAllowBuys         = true;       // Permitir compras
input bool            InpAllowSells        = true;       // Permitir ventas
input double          InpPipSize           = 0.0;        // Tamaño de 1 pip (0 = auto: punto x 10; oro = 0.1)

input group "=== Lote y riesgo ==="
input ENUM_TN_LOT     InpLotMode           = TNLOT_FIJO; // Cómo calcular el lote
input double          InpFixedLot          = 0.10;       // Lote fijo
input double          InpRiskMoney         = 50.0;       // Riesgo por operación en dinero (modo dinero)
input double          InpRiskPct           = 0.5;        // Riesgo % del balance (modo %)

input group "=== Patrón TN ==="
input double          InpMinRangePips      = 60.0;       // Rango mínimo de la vela media (pips)
input double          InpMaxRangePips      = 0.0;        // Rango máximo de la vela media (pips, 0 = sin límite)
input double          InpEntryOffsetPips   = 0.0;        // Adelantar la entrada X pips (+ = se llena antes)
input double          InpSLBufferPips      = 0.0;        // Colchón del SL más allá de la vela media (pips)
input int             InpPendingExpiryBars = 12;         // Cancelar pendiente tras X velas sin llenarse (0 = no)

input group "=== Filtro CRT ==="
input bool            InpUseCRT                = true;   // Usar filtro CRT
input bool            InpCRTRequireSweep       = true;   // La vela media debe barrer el extremo de la vela 1
input bool            InpCRTRequireCloseInside = false;  // ...y cerrar de regreso dentro del rango de la vela 1
input double          InpCRTCancelPct          = 50.0;   // Cancelar pendiente si el precio avanza X% del rango (0 = no)
input ENUM_TN_CRTREF  InpCRTCancelRef          = TNCRT_VELA_MEDIA; // Rango de referencia para el X%

input group "=== Gestión de la operación ==="
input double          InpTP1_R             = 1.0;        // TP1 en múltiplos de R (1.0 = 1:1)
input double          InpPartialAtPctTP1   = 90.0;       // Cerrar parcial al llegar al X% del TP1
input double          InpPartialClosePct   = 75.0;       // % del lote a cerrar en el parcial
input bool            InpMoveToBE          = true;       // Mover SL a Break Even después del parcial
input double          InpBEOffsetPips      = 0.0;        // Pips a favor sobre la entrada al mover a BE
input double          InpTPFinal_R         = 2.0;        // TP final en múltiplos de R (2.0 = 1:2)

input group "=== Sesión de Nueva York ==="
input bool            InpUseSession        = true;       // Operar solo en la ventana de NY
input int             InpSessStartHour     = 8;          // Inicio: hora de NY
input int             InpSessStartMin      = 0;          // Inicio: minuto
input int             InpSessEndHour       = 11;         // Fin: hora de NY
input int             InpSessEndMin        = 0;          // Fin: minuto
input bool            InpCancelAtSessionEnd= true;       // Cancelar pendientes al terminar la ventana
input ENUM_TN_OFFSET  InpOffsetMode        = TNOFF_MANUAL; // Zona horaria del servidor
input int             InpServerGMTWinter   = 2;          // GMT del servidor en invierno (Vantage/XM = 2)
input ENUM_TN_DST     InpServerDST         = TNDST_USA;  // Regla de horario de verano del servidor

input group "=== Protecciones ==="
input double          InpMaxSpreadPips     = 5.0;        // Spread máximo para colocar orden (pips, 0 = sin filtro)
input int             InpMaxTradesPerDay   = 3;          // Máximo de entradas por día (0 = sin límite)
input double          InpMaxDailyLossMoney = 0.0;        // Pérdida diaria máxima en dinero (0 = no)
input bool            InpReplacePending    = false;      // Una señal nueva reemplaza a la pendiente anterior
input int             InpSlippagePoints    = 30;         // Deslizamiento máximo en cierres (puntos)

input group "=== VPS y registros ==="
input ENUM_TN_LOG     InpLogLevel          = TNLOG_NORMAL; // Nivel de registro
input bool            InpLogToFile         = true;       // Guardar log diario en MQL5/Files/TN_BOT
input int             InpHeartbeatMin      = 60;         // Latido en el log cada X minutos (0 = no)
input bool            InpShowPanel         = true;       // Mostrar panel en el gráfico
input int             InpMaxRetries        = 3;          // Reintentos ante errores temporales
input int             InpRetryDelayMs      = 500;        // Espera entre reintentos (ms)
input int             InpMinTradesTester   = 200;        // Backtest: mínimo de operaciones para puntuar

//+------------------------------------------------------------------+
//| Estructuras y variables globales                                  |
//+------------------------------------------------------------------+
struct TNPosInfo                 // datos originales de una posición (para parcial y BE)
  {
   ulong  ticket;
   double entry;                 // precio planeado de entrada (precio de la LIMIT)
   double risk;                  // R en precio (entrada - SL original)
   double initVol;               // volumen inicial
  };

struct TNTrack                   // seguimiento de cada operación completa (estadísticas)
  {
   ulong  id;
   int    dir;
   double volOpen;
   double profit;
   double riskMoney;
   double rPips;
   bool   partial;
  };

struct TNStats
  {
   int    total;
   int    wins;
   int    losses;
   int    fullSL;
   int    partialBE;
   int    partialTP;
   int    tpNoPartial;
   int    other;
   double grossWin;
   double grossLoss;
   double sumR;
   double pipsWinners;
   double pipsLosers;
  };

CTrade          g_trade;
ENUM_TIMEFRAMES g_tf = PERIOD_M5;
double          g_pip = 0, g_point = 0, g_tickSize = 0;
int             g_digits = 0;
bool            g_isTester = false, g_isVisual = false, g_hedging = true;
MqlTick         g_tick;
datetime        g_lastBarTime = 0;
int             g_fillIdx = 0;

// conexión / VPS
bool            g_wasConnected = true;
bool            g_wasTradeReady = true;
datetime        g_discSince = 0;
datetime        g_lastHeartbeat = 0;

// control diario
datetime        g_dayStamp = 0;
double          g_closedToday = 0;
double          g_floating = 0;
int             g_tradesToday = 0;
bool            g_needDailyRefresh = true;
bool            g_dailyLossHit = false;

// panel
string          g_lastSignalMsg = "(sin señales todavía)";
string          g_pendingInfo = "";
string          g_positionInfo = "";

// caché / estadísticas / anti-spam de logs
TNPosInfo       g_posCache[];
TNTrack         g_track[];
TNStats         g_st;
string          g_thKey[];
datetime        g_thTime[];

//+------------------------------------------------------------------+
//| Utilidades de formato                                             |
//+------------------------------------------------------------------+
string P(double price)    { return DoubleToString(price, g_digits); }
string Money(double v)    { return DoubleToString(v, 2); }
string Lots(double v)     { return DoubleToString(v, 2); }
string PipsStr(double d)  { return DoubleToString(d / g_pip, 1); }
string TFName()           { string s = EnumToString(g_tf); StringReplace(s, "PERIOD_", ""); return s; }
datetime NowAny()         { return g_isTester ? TimeCurrent() : TimeLocal(); }
datetime DayStart(datetime t) { return (datetime)((long)t - ((long)t % 86400)); }

//+------------------------------------------------------------------+
//| Registro (log)                                                    |
//+------------------------------------------------------------------+
void AppendFile(string line)
  {
   string fn = "TN_BOT\\" + _Symbol + "_" + IntegerToString(InpMagic) + "_" + TimeToString(TimeCurrent(), TIME_DATE) + ".log";
   int h = FileOpen(fn, FILE_READ | FILE_WRITE | FILE_TXT | FILE_ANSI | FILE_SHARE_READ | FILE_SHARE_WRITE);
   if(h == INVALID_HANDLE)
      return;
   FileSeek(h, 0, SEEK_END);
   FileWriteString(h, TimeToString(TimeLocal(), TIME_DATE | TIME_SECONDS) + " " + line + "\r\n");
   FileClose(h);
  }

datetime ServerToNY(datetime t);   // declaración adelantada

void WriteLog(string tag, string msg)
  {
   datetime srv = TimeCurrent();
   string line = "[TN " + tag + "] srv " + TimeToString(srv, TIME_DATE | TIME_SECONDS) +
                 " | NY " + TimeToString(ServerToNY(srv), TIME_MINUTES | TIME_SECONDS) + " | " + msg;
   Print(line);
   if(InpLogToFile && !g_isTester)
      AppendFile(line);
  }

void LogErr(string m)  { WriteLog("ERROR", m); }
void LogWarn(string m) { WriteLog("AVISO", m); }
void LogInfo(string m) { if(InpLogLevel >= TNLOG_NORMAL)  WriteLog("INFO", m); }
void LogDet(string m)  { if(InpLogLevel >= TNLOG_DETALLE) WriteLog("DET", m); }

// Devuelve true si se puede escribir el mensaje "key" (máximo uno cada X segundos)
bool Throttle(string key, int seconds)
  {
   datetime now = NowAny();
   int n = ArraySize(g_thKey);
   for(int i = 0; i < n; i++)
     {
      if(g_thKey[i] == key)
        {
         if((long)(now - g_thTime[i]) < seconds)
            return false;
         g_thTime[i] = now;
         return true;
        }
     }
   ArrayResize(g_thKey, n + 1);
   ArrayResize(g_thTime, n + 1);
   g_thKey[n] = key;
   g_thTime[n] = now;
   return true;
  }

//+------------------------------------------------------------------+
//| Conversión de horarios: servidor -> UTC -> Nueva York             |
//+------------------------------------------------------------------+
datetime MakeTime(int y, int mo, int d, int h, int mi)
  {
   MqlDateTime s;
   ZeroMemory(s);
   s.year = y; s.mon = mo; s.day = d; s.hour = h; s.min = mi; s.sec = 0;
   return StructToTime(s);
  }

int DayOfWeekOf(int y, int mo, int d)
  {
   MqlDateTime s;
   TimeToStruct(MakeTime(y, mo, d, 0, 0), s);
   return s.day_of_week;               // 0 = domingo
  }

int DaysInMonth(int y, int mo)
  {
   if(mo == 2)
      return (((y % 4 == 0) && (y % 100 != 0)) || (y % 400 == 0)) ? 29 : 28;
   if(mo == 4 || mo == 6 || mo == 9 || mo == 11)
      return 30;
   return 31;
  }

int NthSunday(int y, int mo, int n)
  {
   int dow = DayOfWeekOf(y, mo, 1);
   int first = 1 + (7 - dow) % 7;
   return first + 7 * (n - 1);
  }

int LastSunday(int y, int mo)
  {
   int last = DaysInMonth(y, mo);
   return last - DayOfWeekOf(y, mo, last);
  }

// Horario de verano de EE. UU.: 2º domingo de marzo 2:00 a 1er domingo de noviembre 2:00 (hora local)
bool IsUSDST_UTC(datetime utc)
  {
   MqlDateTime s;
   TimeToStruct(utc, s);
   datetime start = MakeTime(s.year, 3,  NthSunday(s.year, 3, 2),  7, 0);  // 02:00 EST = 07:00 UTC
   datetime end   = MakeTime(s.year, 11, NthSunday(s.year, 11, 1), 6, 0);  // 02:00 EDT = 06:00 UTC
   return (utc >= start && utc < end);
  }

// Horario de verano europeo: último domingo de marzo 01:00 UTC a último domingo de octubre 01:00 UTC
bool IsEUDST_UTC(datetime utc)
  {
   MqlDateTime s;
   TimeToStruct(utc, s);
   datetime start = MakeTime(s.year, 3,  LastSunday(s.year, 3),  1, 0);
   datetime end   = MakeTime(s.year, 10, LastSunday(s.year, 10), 1, 0);
   return (utc >= start && utc < end);
  }

int ManualServerOffsetSec(datetime serverTime)
  {
   int base = InpServerGMTWinter * 3600;
   datetime utcGuess = serverTime - base;
   if(InpServerDST == TNDST_USA && IsUSDST_UTC(utcGuess))
      return base + 3600;
   if(InpServerDST == TNDST_EUROPA && IsEUDST_UTC(utcGuess))
      return base + 3600;
   return base;
  }

int RealServerOffsetSec()
  {
   long diff = (long)(TimeTradeServer() - TimeGMT());
   return (int)(MathRound((double)diff / 900.0) * 900.0);   // redondeo a 15 minutos
  }

int ServerGMTOffsetSec(datetime serverTime)
  {
   if(InpOffsetMode == TNOFF_AUTO && !g_isTester)
      return RealServerOffsetSec();
   return ManualServerOffsetSec(serverTime);
  }

datetime ServerToUTC(datetime t) { return t - ServerGMTOffsetSec(t); }
datetime UTCToNY(datetime utc)   { return utc - 5 * 3600 + (IsUSDST_UTC(utc) ? 3600 : 0); }
datetime ServerToNY(datetime t)  { return UTCToNY(ServerToUTC(t)); }

bool InSessionNY(datetime serverTime)
  {
   if(!InpUseSession)
      return true;
   MqlDateTime s;
   TimeToStruct(ServerToNY(serverTime), s);
   if(s.day_of_week == 0 || s.day_of_week == 6)
      return false;
   int m = s.hour * 60 + s.min;
   int a = InpSessStartHour * 60 + InpSessStartMin;
   int b = InpSessEndHour * 60 + InpSessEndMin;
   if(a <= b)
      return (m >= a && m < b);
   return (m >= a || m < b);
  }

string SessionLabel()
  {
   return StringFormat("%02d:%02d-%02d:%02d NY", InpSessStartHour, InpSessStartMin, InpSessEndHour, InpSessEndMin);
  }

string GMTLabel(int sec)
  {
   int h = sec / 3600;
   return "GMT" + (h >= 0 ? "+" : "") + IntegerToString(h);
  }

void LogSessionEquivalence()
  {
   datetime srv = TimeCurrent();
   if(srv == 0)
      srv = TimeTradeServer();
   datetime utc = ServerToUTC(srv);
   bool dst = IsUSDST_UTC(utc);
   int nyOff = dst ? -4 : -5;
   int srvOff = ServerGMTOffsetSec(srv) / 3600;
   int diff = srvOff - nyOff;
   int sh = ((InpSessStartHour + diff) % 24 + 24) % 24;
   int eh = ((InpSessEndHour + diff) % 24 + 24) % 24;
   LogInfo(StringFormat("Horario: servidor %s, Nueva York GMT%d (%s). Hoy la ventana %s = %02d:%02d-%02d:%02d en la hora del gráfico.",
                        GMTLabel(srvOff * 3600), nyOff, dst ? "EDT, verano" : "EST, invierno",
                        SessionLabel(), sh, InpSessStartMin, eh, InpSessEndMin));
  }

//+------------------------------------------------------------------+
//| Estado de conexión y permisos                                     |
//+------------------------------------------------------------------+
string TradeBlockReason()
  {
   if(g_isTester)
      return "";
   if(!TerminalInfoInteger(TERMINAL_CONNECTED))
      return "sin conexión con el servidor del broker";
   if(!TerminalInfoInteger(TERMINAL_TRADE_ALLOWED))
      return "botón 'Algo Trading' apagado en la terminal";
   if(!MQLInfoInteger(MQL_TRADE_ALLOWED))
      return "el EA no tiene permiso de trading (Propiedades > Común)";
   if(!AccountInfoInteger(ACCOUNT_TRADE_ALLOWED))
      return "la cuenta no permite operar (¿contraseña de inversor?)";
   if(!AccountInfoInteger(ACCOUNT_TRADE_EXPERT))
      return "el broker no permite EAs en esta cuenta";
   return "";
  }

//+------------------------------------------------------------------+
//| Precio y volumen                                                  |
//+------------------------------------------------------------------+
double NormPrice(double p)
  {
   if(g_tickSize <= 0)
      return NormalizeDouble(p, g_digits);
   return NormalizeDouble(MathRound(p / g_tickSize) * g_tickSize, g_digits);
  }

double VolStep()
  {
   double s = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);
   return (s > 0) ? s : 0.01;
  }

int VolDigits()
  {
   double step = VolStep();
   int d = 0;
   while(d < 8 && MathAbs(step * MathPow(10, d) - MathRound(step * MathPow(10, d))) > 1e-8)
      d++;
   return d;
  }

// Redondea el volumen HACIA ABAJO al paso permitido (0.0375 -> 0.03)
double VolFloor(double v)
  {
   double step = VolStep();
   double r = MathFloor(v / step + 1e-7) * step;
   double mx = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX);
   if(mx > 0 && r > mx)
      r = mx;
   return NormalizeDouble(r, VolDigits());
  }

double MinLot()     { return SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN); }
double StopsDist()  { return (double)SymbolInfoInteger(_Symbol, SYMBOL_TRADE_STOPS_LEVEL) * g_point; }
double FreezeDist() { return (double)SymbolInfoInteger(_Symbol, SYMBOL_TRADE_FREEZE_LEVEL) * g_point; }

double CalcLot(bool isBuy, double entry, double sl)
  {
   double lot = 0;
   if(InpLotMode == TNLOT_FIJO)
      lot = InpFixedLot;
   else
     {
      double riskMoney = (InpLotMode == TNLOT_DINERO) ? InpRiskMoney
                         : AccountInfoDouble(ACCOUNT_BALANCE) * InpRiskPct / 100.0;
      double pl = 0;
      if(!OrderCalcProfit(isBuy ? ORDER_TYPE_BUY : ORDER_TYPE_SELL, _Symbol, 1.0, entry, sl, pl) || pl == 0)
        {
         double tv = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE_LOSS);
         if(tv <= 0)
            tv = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE);
         pl = -MathAbs(entry - sl) / g_tickSize * tv;
        }
      double lossPerLot = MathAbs(pl);
      if(lossPerLot <= 0)
         return 0;
      lot = riskMoney / lossPerLot;
     }
   lot = VolFloor(lot);
   if(lot < MinLot() - 1e-9)
     {
      LogWarn(StringFormat("Lote calculado %s menor al mínimo del broker %s: no se opera.", Lots(lot), Lots(MinLot())));
      return 0;
     }
   return lot;
  }

double RiskMoneyOf(bool isBuy, double vol, double entry, double sl)
  {
   double pl = 0;
   if(OrderCalcProfit(isBuy ? ORDER_TYPE_BUY : ORDER_TYPE_SELL, _Symbol, vol, entry, sl, pl))
      return MathAbs(pl);
   return 0;
  }

// Volumen del cierre parcial, redondeado hacia abajo. 0 = no se puede hacer parcial.
double PartialVolume(double initVol)
  {
   if(InpPartialClosePct <= 0)
      return 0;
   double cv = VolFloor(initVol * InpPartialClosePct / 100.0);
   if(cv < MinLot() - 1e-9)
      return 0;
   return cv;
  }

//+------------------------------------------------------------------+
//| Envío de operaciones con reintentos                               |
//+------------------------------------------------------------------+
bool IsRetryable(uint rc)
  {
   return (rc == TRADE_RETCODE_REQUOTE || rc == TRADE_RETCODE_PRICE_CHANGED ||
           rc == TRADE_RETCODE_PRICE_OFF || rc == TRADE_RETCODE_TIMEOUT ||
           rc == TRADE_RETCODE_CONNECTION || rc == TRADE_RETCODE_TOO_MANY_REQUESTS ||
           rc == TRADE_RETCODE_LOCKED || rc == TRADE_RETCODE_ERROR || rc == 0);
  }

void NextFilling()
  {
   ENUM_ORDER_TYPE_FILLING modes[3] = {ORDER_FILLING_FOK, ORDER_FILLING_IOC, ORDER_FILLING_RETURN};
   g_fillIdx = (g_fillIdx + 1) % 3;
   g_trade.SetTypeFilling(modes[g_fillIdx]);
   LogWarn("El broker rechazó el tipo de llenado; se prueba con " + EnumToString(modes[g_fillIdx]));
  }

bool DoTrade(ENUM_TN_OP op, ulong ticket, double vol, double price, double sl, double tp, string cmt, string what)
  {
   int maxA = MathMax(1, InpMaxRetries);
   int fillSwitches = 0;
   for(int a = 1; a <= maxA; a++)
     {
      string block = TradeBlockReason();
      if(block != "")
        {
         if(Throttle("blk" + what, 30))
            LogWarn(what + ": no se envía (" + block + "). Se reintentará al restablecerse.");
         return false;
        }
      ResetLastError();
      bool sent = false;
      switch(op)
        {
         case TNOP_BUYLIMIT:
            sent = g_trade.BuyLimit(vol, price, _Symbol, sl, tp, ORDER_TIME_GTC, 0, cmt);
            break;
         case TNOP_SELLLIMIT:
            sent = g_trade.SellLimit(vol, price, _Symbol, sl, tp, ORDER_TIME_GTC, 0, cmt);
            break;
         case TNOP_DELETE:
            sent = g_trade.OrderDelete(ticket);
            break;
         case TNOP_MODIFY:
            sent = g_trade.PositionModify(ticket, sl, tp);
            break;
         case TNOP_CLOSEPART:
            if(g_hedging)
               sent = g_trade.PositionClosePartial(ticket, vol);
            else
               sent = g_trade.PositionClosePartial(_Symbol, vol);
            break;
        }
      uint rc = g_trade.ResultRetcode();
      if(sent && (rc == TRADE_RETCODE_DONE || rc == TRADE_RETCODE_PLACED || rc == TRADE_RETCODE_DONE_PARTIAL))
        {
         LogDet(what + " OK (código " + IntegerToString(rc) + ")");
         return true;
        }
      int err = GetLastError();
      LogErr(StringFormat("%s FALLÓ (intento %d/%d): código %d - %s | error %d",
                          what, a, maxA, (int)rc, g_trade.ResultRetcodeDescription(), err));
      if(rc == TRADE_RETCODE_INVALID_FILL && fillSwitches < 2)
        {
         NextFilling();
         fillSwitches++;
         a--;
         continue;
        }
      if(!IsRetryable(rc))
         return false;
      if(a < maxA)
         Sleep(InpRetryDelayMs);
      SymbolInfoTick(_Symbol, g_tick);
     }
   return false;
  }

//+------------------------------------------------------------------+
//| Conteos                                                           |
//+------------------------------------------------------------------+
bool IsMine(string sym, long magic) { return (sym == _Symbol && magic == InpMagic); }

int CountMyPositions()
  {
   int c = 0;
   for(int i = PositionsTotal() - 1; i >= 0; i--)
     {
      ulong t = PositionGetTicket(i);
      if(t == 0)
         continue;
      if(IsMine(PositionGetString(POSITION_SYMBOL), PositionGetInteger(POSITION_MAGIC)))
         c++;
     }
   return c;
  }

int CountMyPendings()
  {
   int c = 0;
   for(int i = OrdersTotal() - 1; i >= 0; i--)
     {
      ulong t = OrderGetTicket(i);
      if(t == 0)
         continue;
      if(IsMine(OrderGetString(ORDER_SYMBOL), OrderGetInteger(ORDER_MAGIC)))
         c++;
     }
   return c;
  }

void DeleteAllPendings(string why)
  {
   for(int i = OrdersTotal() - 1; i >= 0; i--)
     {
      ulong t = OrderGetTicket(i);
      if(t == 0)
         continue;
      if(!IsMine(OrderGetString(ORDER_SYMBOL), OrderGetInteger(ORDER_MAGIC)))
         continue;
      if(DoTrade(TNOP_DELETE, t, 0, 0, 0, 0, "", "Cancelar pendiente #" + (string)t))
         LogInfo("Pendiente #" + (string)t + " cancelada -> " + why);
     }
  }

// ¿Ya se colocó una orden LIMIT de este EA durante la vela actual? (evita duplicados tras reinicios)
bool AlreadyTradedBar(datetime bar0)
  {
   for(int i = OrdersTotal() - 1; i >= 0; i--)
     {
      ulong t = OrderGetTicket(i);
      if(t == 0)
         continue;
      if(IsMine(OrderGetString(ORDER_SYMBOL), OrderGetInteger(ORDER_MAGIC)) &&
         (datetime)OrderGetInteger(ORDER_TIME_SETUP) >= bar0)
         return true;
     }
   if(HistorySelect(bar0, TimeCurrent() + 60))
     {
      int n = HistoryOrdersTotal();
      for(int i = 0; i < n; i++)
        {
         ulong o = HistoryOrderGetTicket(i);
         if(o == 0)
            continue;
         if(!IsMine(HistoryOrderGetString(o, ORDER_SYMBOL), HistoryOrderGetInteger(o, ORDER_MAGIC)))
            continue;
         long type = HistoryOrderGetInteger(o, ORDER_TYPE);
         if(type != ORDER_TYPE_BUY_LIMIT && type != ORDER_TYPE_SELL_LIMIT)
            continue;
         if((datetime)HistoryOrderGetInteger(o, ORDER_TIME_SETUP) >= bar0)
            return true;
        }
     }
   return false;
  }

//+------------------------------------------------------------------+
//| Control diario (entradas del día, P/L, límite de pérdida)         |
//+------------------------------------------------------------------+
void RefreshDaily()
  {
   datetime now = TimeCurrent();
   datetime ds = DayStart(now);
   if(ds != g_dayStamp)
     {
      if(g_dayStamp != 0)
         LogInfo("Nuevo día del servidor: se reinician los contadores diarios.");
      g_dayStamp = ds;
      g_dailyLossHit = false;
     }
   g_needDailyRefresh = false;
   double pl = 0;
   int ins = 0;
   if(HistorySelect(ds, now + 86400))
     {
      int n = HistoryDealsTotal();
      for(int i = 0; i < n; i++)
        {
         ulong d = HistoryDealGetTicket(i);
         if(d == 0)
            continue;
         if(!IsMine(HistoryDealGetString(d, DEAL_SYMBOL), HistoryDealGetInteger(d, DEAL_MAGIC)))
            continue;
         pl += HistoryDealGetDouble(d, DEAL_PROFIT) + HistoryDealGetDouble(d, DEAL_COMMISSION) +
               HistoryDealGetDouble(d, DEAL_SWAP) + HistoryDealGetDouble(d, DEAL_FEE);
         if(HistoryDealGetInteger(d, DEAL_ENTRY) == DEAL_ENTRY_IN)
            ins++;
        }
     }
   g_closedToday = pl;
   g_tradesToday = ins;
  }

void UpdateDailyGuard()
  {
   if(InpMaxDailyLossMoney <= 0 || g_dailyLossHit)
      return;
   double tot = g_closedToday + g_floating;
   if(tot <= -InpMaxDailyLossMoney)
     {
      g_dailyLossHit = true;
      LogWarn(StringFormat("LÍMITE DE PÉRDIDA DIARIA alcanzado (%s <= -%s). No habrá órdenes nuevas hoy y se cancelan las pendientes. Las posiciones abiertas conservan su SL.",
                           Money(tot), Money(InpMaxDailyLossMoney)));
     }
  }

//+------------------------------------------------------------------+
//| Niveles de una orden pendiente                                    |
//|  invalidLvl: si el precio liquida el 100% de la vela media        |
//|  cancelLvl : nivel CRT (X% del rango) en dirección del objetivo   |
//+------------------------------------------------------------------+
bool PendingLevels(bool isBuy, double entry, double sl, datetime setupTime, double &cancelLvl, double &invalidLvl)
  {
   double midH = 0, midL = 0, c1H = 0, c1L = 0;
   bool haveBars = false;
   int s0 = iBarShift(_Symbol, g_tf, setupTime, false);
   if(s0 >= 0)
     {
      midH = iHigh(_Symbol, g_tf, s0 + 2);
      midL = iLow(_Symbol, g_tf, s0 + 2);
      c1H  = iHigh(_Symbol, g_tf, s0 + 3);
      c1L  = iLow(_Symbol, g_tf, s0 + 3);
      haveBars = (midH > 0 && midL > 0 && c1H > 0 && c1L > 0);
     }
   if(!haveBars)      // respaldo: reconstruir desde la propia orden
     {
      if(isBuy) { midH = entry; midL = sl; }
      else      { midH = sl;    midL = entry; }
      c1H = midH;
      c1L = midL;
     }
   invalidLvl = isBuy ? midL : midH;
   cancelLvl = 0;
   if(InpUseCRT && InpCRTCancelPct > 0)
     {
      double f = InpCRTCancelPct / 100.0;
      if(InpCRTCancelRef == TNCRT_VELA_MEDIA)
        {
         double rng = midH - midL;
         cancelLvl = isBuy ? entry + f * rng : entry - f * rng;
        }
      else
        {
         double rng = c1H - c1L;
         cancelLvl = isBuy ? c1L + f * rng : c1H - f * rng;
        }
      cancelLvl = NormPrice(cancelLvl);
     }
   return haveBars;
  }

//+------------------------------------------------------------------+
//| Gestión de órdenes pendientes                                     |
//+------------------------------------------------------------------+
void ManagePendings()
  {
   datetime now = TimeCurrent();
   bool inSess = InSessionNY(now);
   g_pendingInfo = "";
   for(int i = OrdersTotal() - 1; i >= 0; i--)
     {
      ulong t = OrderGetTicket(i);
      if(t == 0)
         continue;
      if(!IsMine(OrderGetString(ORDER_SYMBOL), OrderGetInteger(ORDER_MAGIC)))
         continue;
      long type = OrderGetInteger(ORDER_TYPE);
      if(type != ORDER_TYPE_BUY_LIMIT && type != ORDER_TYPE_SELL_LIMIT)
         continue;
      bool isBuy = (type == ORDER_TYPE_BUY_LIMIT);
      double entry = OrderGetDouble(ORDER_PRICE_OPEN);
      double sl    = OrderGetDouble(ORDER_SL);
      double tp    = OrderGetDouble(ORDER_TP);
      double vol   = OrderGetDouble(ORDER_VOLUME_CURRENT);
      datetime setup = (datetime)OrderGetInteger(ORDER_TIME_SETUP);

      double cxl = 0, inv = 0;
      PendingLevels(isBuy, entry, sl, setup, cxl, inv);
      double bid = g_tick.bid;

      string reason = "";
      if(isBuy ? (bid <= inv) : (bid >= inv))
         reason = "INVALIDADA: el precio liquidó el 100% de la vela media (" + P(inv) + ")";
      else if(cxl > 0 && (isBuy ? (bid >= cxl) : (bid <= cxl)))
         reason = "CRT: el precio llegó al " + DoubleToString(InpCRTCancelPct, 0) + "% del rango (" + P(cxl) + ") sin llenar la orden";
      else if(InpPendingExpiryBars > 0 && now >= setup + InpPendingExpiryBars * PeriodSeconds(g_tf))
         reason = "EXPIRÓ: " + IntegerToString(InpPendingExpiryBars) + " velas sin llenarse";
      else if(InpUseSession && InpCancelAtSessionEnd && !inSess)
         reason = "FIN DE LA VENTANA " + SessionLabel();
      else if(g_dailyLossHit)
         reason = "LÍMITE DE PÉRDIDA DIARIA";

      if(reason != "")
        {
         if(!Throttle("del" + (string)t, 3))
            continue;
         if(DoTrade(TNOP_DELETE, t, 0, 0, 0, 0, "", "Cancelar pendiente #" + (string)t))
           {
            LogInfo("Pendiente #" + (string)t + " cancelada -> " + reason);
            g_lastSignalMsg = "Pendiente cancelada: " + reason;
           }
         continue;
        }
      g_pendingInfo = StringFormat("%s LIMIT %s @ %s | SL %s | TP %s%s",
                                   isBuy ? "BUY" : "SELL", Lots(vol), P(entry), P(sl), P(tp),
                                   cxl > 0 ? " | cancela en " + P(cxl) : "");
     }
  }

//+------------------------------------------------------------------+
//| Datos originales de una posición (sobrevive a reinicios del VPS)  |
//+------------------------------------------------------------------+
bool GetPosInfo(ulong t, double openP, double tp, double vol, TNPosInfo &out)
  {
   int n = ArraySize(g_posCache);
   for(int i = 0; i < n; i++)
     {
      if(g_posCache[i].ticket == t)
        {
         out = g_posCache[i];
         return true;
        }
     }
   TNPosInfo p;
   p.ticket = t; p.entry = 0; p.risk = 0; p.initVol = 0;

   if(HistorySelectByPosition(t))
     {
      ulong ord = 0;
      double v = 0;
      int nd = HistoryDealsTotal();
      for(int k = 0; k < nd; k++)
        {
         ulong d = HistoryDealGetTicket(k);
         if(d == 0)
            continue;
         if(HistoryDealGetInteger(d, DEAL_ENTRY) == DEAL_ENTRY_IN)
           {
            v += HistoryDealGetDouble(d, DEAL_VOLUME);
            if(ord == 0)
               ord = (ulong)HistoryDealGetInteger(d, DEAL_ORDER);
           }
        }
      if(ord > 0 && v > 0)
        {
         double e = HistoryOrderGetDouble(ord, ORDER_PRICE_OPEN);
         double s = HistoryOrderGetDouble(ord, ORDER_SL);
         if(e > 0 && s > 0)
           {
            p.entry = e;
            p.risk = MathAbs(e - s);
            p.initVol = v;
           }
        }
     }
   if(p.risk <= 0)
     {
      if(tp <= 0 || InpTPFinal_R <= 0)
        {
         if(Throttle("pi" + (string)t, 300))
            LogWarn("Posición #" + (string)t + ": no encuentro su SL original ni TP; no puedo gestionar parcial/BE.");
         return false;
        }
      p.entry = openP;
      p.risk = MathAbs(tp - openP) / InpTPFinal_R;
      p.initVol = vol;
      LogWarn("Posición #" + (string)t + ": sin historial del SL original; reconstruyo R desde el TP (R = " + PipsStr(p.risk) + " pips).");
     }
   ArrayResize(g_posCache, n + 1);
   g_posCache[n] = p;
   out = p;
   return true;
  }

void PruneCache()
  {
   for(int i = ArraySize(g_posCache) - 1; i >= 0; i--)
     {
      if(!PositionSelectByTicket(g_posCache[i].ticket))
        {
         int n = ArraySize(g_posCache);
         g_posCache[i] = g_posCache[n - 1];
         ArrayResize(g_posCache, n - 1);
        }
     }
  }

//+------------------------------------------------------------------+
//| Gestión de posiciones: parcial 75% al 90% del TP1 + Break Even    |
//+------------------------------------------------------------------+
void ManagePositions()
  {
   g_floating = 0;
   g_positionInfo = "";
   double step = VolStep();
   double minLot = MinLot();

   for(int i = PositionsTotal() - 1; i >= 0; i--)
     {
      ulong t = PositionGetTicket(i);
      if(t == 0)
         continue;
      if(!IsMine(PositionGetString(POSITION_SYMBOL), PositionGetInteger(POSITION_MAGIC)))
         continue;

      bool   isBuy = (PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY);
      double vol   = PositionGetDouble(POSITION_VOLUME);
      double sl    = PositionGetDouble(POSITION_SL);
      double tp    = PositionGetDouble(POSITION_TP);
      double openP = PositionGetDouble(POSITION_PRICE_OPEN);
      g_floating += PositionGetDouble(POSITION_PROFIT) + PositionGetDouble(POSITION_SWAP);

      TNPosInfo pi;
      if(!GetPosInfo(t, openP, tp, vol, pi))
         continue;

      double price   = isBuy ? g_tick.bid : g_tick.ask;
      double tp1Dist = InpTP1_R * pi.risk;
      double trig    = NormPrice(isBuy ? pi.entry + InpPartialAtPctTP1 / 100.0 * tp1Dist
                                       : pi.entry - InpPartialAtPctTP1 / 100.0 * tp1Dist);
      double bePrice = NormPrice(isBuy ? pi.entry + InpBEOffsetPips * g_pip
                                       : pi.entry - InpBEOffsetPips * g_pip);

      bool partialDone = (vol < pi.initVol - step * 0.5);
      bool beDone  = (sl > 0) && (isBuy ? (sl >= bePrice - g_tickSize * 0.5) : (sl <= bePrice + g_tickSize * 0.5));
      bool reached = isBuy ? (price >= trig) : (price <= trig);
      double cv = PartialVolume(pi.initVol);
      bool canPartial = (cv > 0 && (vol - cv) >= minLot - 1e-9);

      // 1) Cierre parcial
      if(!partialDone && !beDone && reached && canPartial)
        {
         if(Throttle("pc" + (string)t, 2))
           {
            string what = StringFormat("Cierre parcial %s lotes (%.0f%% real) de #%s al %.0f%% del TP1 (%s)",
                                       Lots(cv), 100.0 * cv / pi.initVol, (string)t, InpPartialAtPctTP1, P(trig));
            if(DoTrade(TNOP_CLOSEPART, t, cv, 0, 0, 0, "", what))
              {
               partialDone = true;
               vol -= cv;
               LogInfo(what + " -> OK");
              }
           }
        }

      // 2) Break Even (después del parcial, o directo si el lote es demasiado chico para partir)
      bool wantBE = InpMoveToBE && !beDone && (partialDone || (reached && !canPartial));
      if(wantBE)
        {
         if(!partialDone && Throttle("np" + (string)t, 3600))
            LogWarn("Posición #" + (string)t + ": el lote " + Lots(pi.initVol) + " es demasiado chico para cerrar " +
                    DoubleToString(InpPartialClosePct, 0) + "%; solo se mueve a Break Even.");
         double stopD = MathMax(StopsDist(), FreezeDist());
         bool valid = isBuy ? (bePrice <= g_tick.bid - stopD) : (bePrice >= g_tick.ask + stopD);
         if(valid)
           {
            if(Throttle("be" + (string)t, 2))
               if(DoTrade(TNOP_MODIFY, t, 0, 0, bePrice, tp, "", "Mover SL a Break Even #" + (string)t))
                 {
                  beDone = true;
                  sl = bePrice;
                  LogInfo("Posición #" + (string)t + ": SL movido a Break Even (" + P(bePrice) + ").");
                 }
           }
         else if(Throttle("bew" + (string)t, 60))
            LogWarn("Posición #" + (string)t + ": BE pendiente, el precio está demasiado cerca del nivel (stops level del broker).");
        }

      g_positionInfo = StringFormat("%s %s @ %s | SL %s | TP %s | %s",
                                    isBuy ? "BUY" : "SELL", Lots(vol), P(openP), P(sl), P(tp),
                                    beDone ? "en Break Even" : (partialDone ? "parcial hecho" : "parcial en " + P(trig)));
     }
   PruneCache();
  }

//+------------------------------------------------------------------+
//| Detección del patrón TN y colocación de la orden                  |
//+------------------------------------------------------------------+
void Reject(string tag, string why)
  {
   LogInfo(tag + " -> DESCARTADA: " + why);
   g_lastSignalMsg = tag + " descartada: " + why;
  }

void CheckSignal(datetime bar0)
  {
   MqlRates r[];
   ArraySetAsSeries(r, true);
   if(CopyRates(_Symbol, g_tf, 0, 4, r) < 4)
     {
      LogDet("Historial insuficiente para evaluar el patrón.");
      return;
     }
   // r[3] = vela 1 | r[2] = vela media | r[1] = vela 3 (recién cerrada) | r[0] = vela en curso
   bool c1Up = r[3].close > r[3].open, c1Dn = r[3].close < r[3].open;
   bool mUp  = r[2].close > r[2].open, mDn  = r[2].close < r[2].open;
   bool c3Up = r[1].close > r[1].open, c3Dn = r[1].close < r[1].open;

   int dir = 0;
   if(c1Up && mDn && c3Up)
      dir = 1;
   else if(c1Dn && mUp && c3Dn)
      dir = -1;
   if(dir == 0)
      return;

   bool isBuy = (dir > 0);
   string tag = StringFormat("TN %s (vela media %s)", isBuy ? "COMPRA verde-roja-verde" : "VENTA roja-verde-roja",
                             TimeToString(r[2].time, TIME_DATE | TIME_MINUTES));

   if(!InSessionNY(TimeCurrent()))
     {
      LogDet(tag + " -> fuera de la ventana " + SessionLabel());
      return;
     }
   if(isBuy && !InpAllowBuys)   { Reject(tag, "compras desactivadas"); return; }
   if(!isBuy && !InpAllowSells) { Reject(tag, "ventas desactivadas");  return; }

   long late = (long)(TimeCurrent() - bar0);
   if(late > PeriodSeconds(g_tf) / 2)
     {
      Reject(tag, "señal tardía (la vela actual ya lleva " + IntegerToString(late) + " s; posible reconexión)");
      return;
     }
   string block = TradeBlockReason();
   if(block != "")                  { Reject(tag, "no se puede operar: " + block); return; }
   if(g_dailyLossHit)               { Reject(tag, "límite de pérdida diaria alcanzado"); return; }
   if(InpMaxTradesPerDay > 0 && g_tradesToday >= InpMaxTradesPerDay)
     {
      Reject(tag, "ya hubo " + IntegerToString(g_tradesToday) + " entradas hoy (máximo " + IntegerToString(InpMaxTradesPerDay) + ")");
      return;
     }
   if(CountMyPositions() > 0)       { Reject(tag, "ya hay una posición abierta"); return; }
   int nPend = CountMyPendings();
   if(nPend > 0 && !InpReplacePending) { Reject(tag, "ya hay una orden pendiente"); return; }
   if(AlreadyTradedBar(bar0))       { Reject(tag, "ya se colocó una orden en esta vela"); return; }

   //--- tamaño de la vela media
   double midH = r[2].high, midL = r[2].low;
   double rngPips = (midH - midL) / g_pip;
   if(rngPips < InpMinRangePips)
     {
      Reject(tag, StringFormat("rango de la vela media %.1f pips < mínimo %.1f", rngPips, InpMinRangePips));
      return;
     }
   if(InpMaxRangePips > 0 && rngPips > InpMaxRangePips)
     {
      Reject(tag, StringFormat("rango de la vela media %.1f pips > máximo %.1f", rngPips, InpMaxRangePips));
      return;
     }

   //--- filtro CRT (barrido de liquidez de la vela 1)
   if(InpUseCRT)
     {
      double c1H = r[3].high, c1L = r[3].low;
      if(InpCRTRequireSweep)
        {
         bool swept = isBuy ? (midL < c1L) : (midH > c1H);
         if(!swept)
           {
            Reject(tag, isBuy ? "CRT: la vela media no barrió el mínimo de la vela 1 (" + P(c1L) + ")"
                              : "CRT: la vela media no barrió el máximo de la vela 1 (" + P(c1H) + ")");
            return;
           }
        }
      if(InpCRTRequireCloseInside)
        {
         bool inside = isBuy ? (r[2].close > c1L) : (r[2].close < c1H);
         if(!inside)
           {
            Reject(tag, "CRT: la vela media no cerró de regreso dentro del rango de la vela 1");
            return;
           }
        }
     }

   //--- niveles: entrada en la punta de la vela media, SL en el extremo opuesto
   double entry = NormPrice(isBuy ? midH + InpEntryOffsetPips * g_pip : midL - InpEntryOffsetPips * g_pip);
   double sl    = NormPrice(isBuy ? midL - InpSLBufferPips * g_pip    : midH + InpSLBufferPips * g_pip);
   double risk  = MathAbs(entry - sl);
   if(risk <= 0 || (isBuy ? sl >= entry : sl <= entry))
     {
      Reject(tag, "niveles inválidos (revisa el adelanto de entrada y el colchón del SL)");
      return;
     }
   double tp = NormPrice(isBuy ? entry + InpTPFinal_R * risk : entry - InpTPFinal_R * risk);

   double spreadPips = (g_tick.ask - g_tick.bid) / g_pip;
   if(InpMaxSpreadPips > 0 && spreadPips > InpMaxSpreadPips)
     {
      Reject(tag, StringFormat("spread %.1f pips > máximo %.1f", spreadPips, InpMaxSpreadPips));
      return;
     }

   double stopD = StopsDist();
   if(risk < stopD)
     {
      Reject(tag, "SL más cerca que el mínimo del broker (stops level)");
      return;
     }
   bool limitOk = isBuy ? (g_tick.ask > entry + stopD) : (g_tick.bid < entry - stopD);
   if(!limitOk)
     {
      Reject(tag, StringFormat("el precio actual (%s) ya está %s la entrada %s; una orden LIMIT no es válida ahí",
                               P(isBuy ? g_tick.ask : g_tick.bid), isBuy ? "por debajo de" : "por encima de", P(entry)));
      return;
     }

   double cxl = 0, inv = 0;
   PendingLevels(isBuy, entry, sl, bar0, cxl, inv);
   if(cxl > 0 && (isBuy ? (g_tick.bid >= cxl) : (g_tick.bid <= cxl)))
     {
      Reject(tag, "CRT: el precio ya pasó el nivel de cancelación " + P(cxl) + " (el movimiento se fue sin ti)");
      return;
     }

   //--- lote y margen
   double lot = CalcLot(isBuy, entry, sl);
   if(lot <= 0)
     {
      Reject(tag, "lote inválido");
      return;
     }
   double margin = 0;
   if(OrderCalcMargin(isBuy ? ORDER_TYPE_BUY : ORDER_TYPE_SELL, _Symbol, lot, entry, margin) &&
      margin > AccountInfoDouble(ACCOUNT_MARGIN_FREE))
     {
      Reject(tag, "margen libre insuficiente (" + Money(margin) + " requerido)");
      return;
     }

   if(nPend > 0 && InpReplacePending)
      DeleteAllPendings("reemplazada por una señal nueva");

   //--- envío: una sola orden con SL y TP adjuntos (regla de prop firm)
   string cmt = StringSubstr(InpComment + (isBuy ? " B " : " S ") + TimeToString(r[2].time, TIME_MINUTES), 0, 31);
   double riskMoney = RiskMoneyOf(isBuy, lot, entry, sl);
   double tp1 = isBuy ? entry + InpTP1_R * risk : entry - InpTP1_R * risk;
   double trig = isBuy ? entry + InpPartialAtPctTP1 / 100.0 * InpTP1_R * risk
                       : entry - InpPartialAtPctTP1 / 100.0 * InpTP1_R * risk;
   string what = StringFormat("Colocar %s LIMIT %s lotes @ %s", isBuy ? "BUY" : "SELL", Lots(lot), P(entry));

   if(DoTrade(isBuy ? TNOP_BUYLIMIT : TNOP_SELLLIMIT, 0, lot, entry, sl, tp, cmt, what))
     {
      string msg = StringFormat("ORDEN COLOCADA #%s: %s LIMIT %s lotes @ %s | SL %s (%.1f pips, riesgo %s %s) | TP1 %s | parcial %.0f%% en %s | TP final %s (1:%.1f)%s",
                                (string)g_trade.ResultOrder(), isBuy ? "BUY" : "SELL", Lots(lot), P(entry),
                                P(sl), risk / g_pip, Money(riskMoney), AccountInfoString(ACCOUNT_CURRENCY),
                                P(NormPrice(tp1)), InpPartialClosePct, P(NormPrice(trig)), P(tp), InpTPFinal_R,
                                cxl > 0 ? " | se cancela si toca " + P(cxl) : "");
      LogInfo(tag + " -> " + msg);
      g_lastSignalMsg = msg;
     }
   else
      g_lastSignalMsg = tag + ": falló el envío (ver log)";
  }

//+------------------------------------------------------------------+
//| Estadísticas por operación completa (no por cierre parcial)       |
//+------------------------------------------------------------------+
int TrackFind(ulong id)
  {
   for(int i = 0; i < ArraySize(g_track); i++)
      if(g_track[i].id == id)
         return i;
   return -1;
  }

void TrackRemove(int k)
  {
   int n = ArraySize(g_track);
   if(k < 0 || k >= n)
      return;
   g_track[k] = g_track[n - 1];
   ArrayResize(g_track, n - 1);
  }

string ReasonText(long r)
  {
   switch((int)r)
     {
      case DEAL_REASON_SL:     return "SL";
      case DEAL_REASON_TP:     return "TP";
      case DEAL_REASON_EXPERT: return "EA";
      case DEAL_REASON_CLIENT: return "manual (PC)";
      case DEAL_REASON_MOBILE: return "manual (móvil)";
      case DEAL_REASON_WEB:    return "manual (web)";
      case DEAL_REASON_SO:     return "stop out";
     }
   return "otro";
  }

void FinalizeTrack(int k, long reason)
  {
   TNTrack t = g_track[k];
   bool isSL = (reason == DEAL_REASON_SL);
   bool isTP = (reason == DEAL_REASON_TP);
   string cls;
   if(!t.partial && isSL && t.profit < 0)  { cls = "SL completo";           g_st.fullSL++; }
   else if(t.partial && isTP)              { cls = "Parcial + TP final";    g_st.partialTP++; }
   else if(t.partial && isSL)              { cls = "Parcial + Break Even";  g_st.partialBE++; }
   else if(!t.partial && isTP)             { cls = "TP final sin parcial";  g_st.tpNoPartial++; }
   else                                    { cls = "Otro (" + ReasonText(reason) + ")"; g_st.other++; }

   double R = (t.riskMoney > 0) ? t.profit / t.riskMoney : 0;
   g_st.total++;
   g_st.sumR += R;
   if(t.profit > 0)
     {
      g_st.wins++;
      g_st.grossWin += t.profit;
      g_st.pipsWinners += t.rPips;
     }
   else
     {
      g_st.losses++;
      g_st.grossLoss += -t.profit;
      g_st.pipsLosers += t.rPips;
     }
   LogInfo(StringFormat("OPERACIÓN TERMINADA #%s: %s | resultado %s (%+.2f R) | SL original %.1f pips",
                        (string)t.id, cls, Money(t.profit), R, t.rPips));
   TrackRemove(k);
  }

void PrintStats()
  {
   if(g_st.total == 0)
     {
      WriteLog("STATS", "Sin operaciones cerradas en esta ejecución.");
      return;
     }
   double avgWin  = g_st.wins   > 0 ? g_st.grossWin  / g_st.wins   : 0;
   double avgLoss = g_st.losses > 0 ? g_st.grossLoss / g_st.losses : 0;
   double pf      = g_st.grossLoss > 0 ? g_st.grossWin / g_st.grossLoss : 0;
   double wr      = 100.0 * g_st.wins / g_st.total;
   double beWR    = (avgWin + avgLoss) > 0 ? 100.0 * avgLoss / (avgWin + avgLoss) : 0;
   WriteLog("STATS", "===== ESTADÍSTICAS TN (por operación completa; MT5 cuenta cada parcial como operación aparte) =====");
   WriteLog("STATS", StringFormat("Operaciones: %d | Ganadoras: %d (%.1f%%) | Perdedoras: %d", g_st.total, g_st.wins, wr, g_st.losses));
   WriteLog("STATS", StringFormat("Factor de beneficio: %.2f | Expectativa: %+.3f R por operación", pf, g_st.sumR / g_st.total));
   WriteLog("STATS", StringFormat("Ganancia media: %s | Pérdida media: %s | Proporción: %.2f | Win rate necesario para empatar: %.1f%%",
                                  Money(avgWin), Money(avgLoss), avgLoss > 0 ? avgWin / avgLoss : 0, beWR));
   WriteLog("STATS", StringFormat("SL completo: %d (%.1f%%) | Parcial+BE: %d | Parcial+TP final: %d | TP sin parcial: %d | Otras: %d",
                                  g_st.fullSL, 100.0 * g_st.fullSL / g_st.total, g_st.partialBE, g_st.partialTP, g_st.tpNoPartial, g_st.other));
   WriteLog("STATS", StringFormat("SL medio de las ganadoras: %.1f pips | SL medio de las perdedoras: %.1f pips",
                                  g_st.wins > 0 ? g_st.pipsWinners / g_st.wins : 0,
                                  g_st.losses > 0 ? g_st.pipsLosers / g_st.losses : 0));
  }

//+------------------------------------------------------------------+
//| Eventos de trading: logs claros de cada llenado y cierre          |
//+------------------------------------------------------------------+
void OnTradeTransaction(const MqlTradeTransaction &trans, const MqlTradeRequest &request, const MqlTradeResult &result)
  {
   if(trans.type != TRADE_TRANSACTION_DEAL_ADD)
      return;
   if(!HistoryDealSelect(trans.deal))
      return;
   if(!IsMine(HistoryDealGetString(trans.deal, DEAL_SYMBOL), HistoryDealGetInteger(trans.deal, DEAL_MAGIC)))
      return;

   g_needDailyRefresh = true;
   long   entryType = HistoryDealGetInteger(trans.deal, DEAL_ENTRY);
   ulong  posId     = (ulong)HistoryDealGetInteger(trans.deal, DEAL_POSITION_ID);
   double vol       = HistoryDealGetDouble(trans.deal, DEAL_VOLUME);
   double price     = HistoryDealGetDouble(trans.deal, DEAL_PRICE);
   long   reason    = HistoryDealGetInteger(trans.deal, DEAL_REASON);
   long   dtype     = HistoryDealGetInteger(trans.deal, DEAL_TYPE);
   ulong  ord       = (ulong)HistoryDealGetInteger(trans.deal, DEAL_ORDER);
   double pnl       = HistoryDealGetDouble(trans.deal, DEAL_PROFIT) + HistoryDealGetDouble(trans.deal, DEAL_COMMISSION) +
                      HistoryDealGetDouble(trans.deal, DEAL_SWAP) + HistoryDealGetDouble(trans.deal, DEAL_FEE);

   if(entryType == DEAL_ENTRY_IN)
     {
      bool isBuy = (dtype == DEAL_TYPE_BUY);
      double oEntry = price, oSL = 0;
      if(HistoryOrderSelect(ord))
        {
         oEntry = HistoryOrderGetDouble(ord, ORDER_PRICE_OPEN);
         oSL    = HistoryOrderGetDouble(ord, ORDER_SL);
        }
      if(oSL <= 0 && PositionSelectByTicket(posId))
         oSL = PositionGetDouble(POSITION_SL);
      if(oEntry <= 0)
         oEntry = price;
      double riskMoney = (oSL > 0) ? RiskMoneyOf(isBuy, vol, oEntry, oSL) : 0;
      int k = TrackFind(posId);
      if(k < 0)
        {
         k = ArraySize(g_track);
         ArrayResize(g_track, k + 1);
         g_track[k].id = posId;
         g_track[k].dir = isBuy ? 1 : -1;
         g_track[k].volOpen = 0;
         g_track[k].profit = 0;
         g_track[k].riskMoney = 0;
         g_track[k].rPips = (oSL > 0) ? MathAbs(oEntry - oSL) / g_pip : 0;
         g_track[k].partial = false;
        }
      g_track[k].volOpen += vol;
      g_track[k].profit += pnl;
      g_track[k].riskMoney += riskMoney;
      LogInfo(StringFormat("ENTRADA LLENADA #%s: %s %s lotes @ %s | SL %s | riesgo %s %s",
                           (string)posId, isBuy ? "BUY" : "SELL", Lots(vol), P(price), P(oSL),
                           Money(riskMoney), AccountInfoString(ACCOUNT_CURRENCY)));
      return;
     }

   if(entryType == DEAL_ENTRY_OUT || entryType == DEAL_ENTRY_OUT_BY)
     {
      int k = TrackFind(posId);
      if(k < 0)
        {
         LogInfo(StringFormat("CIERRE #%s: %s lotes @ %s por %s | %s (posición abierta antes de iniciar el EA)",
                              (string)posId, Lots(vol), P(price), ReasonText(reason), Money(pnl)));
         return;
        }
      g_track[k].profit += pnl;
      g_track[k].volOpen -= vol;
      if(g_track[k].volOpen > 1e-6)
        {
         g_track[k].partial = true;
         LogInfo(StringFormat("CIERRE PARCIAL #%s: %s lotes @ %s | %s | quedan %s lotes",
                              (string)posId, Lots(vol), P(price), Money(pnl), Lots(g_track[k].volOpen)));
         return;
        }
      LogInfo(StringFormat("CIERRE FINAL #%s: %s lotes @ %s por %s | %s",
                           (string)posId, Lots(vol), P(price), ReasonText(reason), Money(pnl)));
      FinalizeTrack(k, reason);
     }
  }

//+------------------------------------------------------------------+
//| VPS: conexión, reconexión, latido y panel                         |
//+------------------------------------------------------------------+
void Resync(string why)
  {
   g_needDailyRefresh = true;
   ArrayResize(g_posCache, 0);
   if(SymbolInfoTick(_Symbol, g_tick) && g_tick.bid > 0)
     {
      RefreshDaily();
      ManagePendings();
      ManagePositions();
      UpdateDailyGuard();
     }
   LogInfo(StringFormat("Resincronizado (%s): %d pendiente(s) y %d posición(es) de este EA bajo gestión.",
                        why, CountMyPendings(), CountMyPositions()));
  }

void MonitorConnection()
  {
   bool conn = (bool)TerminalInfoInteger(TERMINAL_CONNECTED);
   if(conn != g_wasConnected)
     {
      if(!conn)
        {
         g_discSince = TimeLocal();
         LogWarn("CONEXIÓN PERDIDA con el broker. Las órdenes, SL y TP ya enviados siguen en el servidor; el EA reintentará al reconectar.");
        }
      else
        {
         long secs = (long)(TimeLocal() - g_discSince);
         LogWarn("RECONECTADO después de " + IntegerToString(secs) + " s. Resincronizando órdenes y posiciones...");
         Resync("reconexión");
        }
      g_wasConnected = conn;
     }
   string block = TradeBlockReason();
   bool ready = (block == "");
   if(ready != g_wasTradeReady)
     {
      if(!ready)
         LogWarn("Trading BLOQUEADO: " + block);
      else
         LogInfo("Trading habilitado de nuevo.");
      g_wasTradeReady = ready;
     }
  }

void Heartbeat()
  {
   if(InpHeartbeatMin <= 0 || g_isTester)
      return;
   if((long)(TimeLocal() - g_lastHeartbeat) < InpHeartbeatMin * 60)
      return;
   g_lastHeartbeat = TimeLocal();
   double ping = TerminalInfoInteger(TERMINAL_PING_LAST) / 1000.0;
   LogInfo(StringFormat("LATIDO: conectado=%s | ping %.0f ms | spread %.1f pips | pendientes %d | posiciones %d | entradas hoy %d | P/L hoy %s | ventana %s",
                        TerminalInfoInteger(TERMINAL_CONNECTED) ? "sí" : "NO", ping,
                        (g_tick.ask - g_tick.bid) / g_pip, CountMyPendings(), CountMyPositions(), g_tradesToday,
                        Money(g_closedToday + g_floating), InSessionNY(TimeCurrent()) ? "ACTIVA" : "cerrada"));
  }

void UpdatePanel()
  {
   if(!InpShowPanel || (g_isTester && !g_isVisual))
      return;
   datetime srv = TimeCurrent();
   datetime utc = ServerToUTC(srv);
   bool dst = IsUSDST_UTC(utc);
   string block = TradeBlockReason();
   string s = "";
   s += "TN_BOT v" + TN_VERSION + " | " + _Symbol + " " + TFName() + " | Magic " + IntegerToString(InpMagic) + "\n";
   s += "Conexión: " + (TerminalInfoInteger(TERMINAL_CONNECTED) ? "OK" : "DESCONECTADO") +
        " | Trading: " + (block == "" ? "OK" : block) + "\n";
   s += "Servidor " + TimeToString(srv, TIME_MINUTES) + " (" + GMTLabel(ServerGMTOffsetSec(srv)) + ") | Nueva York " +
        TimeToString(UTCToNY(utc), TIME_MINUTES) + (dst ? " (EDT)" : " (EST)") + "\n";
   s += "Ventana " + SessionLabel() + ": " + (InpUseSession ? (InSessionNY(srv) ? "ACTIVA" : "cerrada") : "filtro apagado") + "\n";
   s += StringFormat("Spread: %.1f pips (máx %.1f)\n", (g_tick.ask - g_tick.bid) / g_pip, InpMaxSpreadPips);
   s += "Hoy: " + IntegerToString(g_tradesToday) + " entradas | P/L hoy: " + Money(g_closedToday + g_floating) +
        (g_dailyLossHit ? " | LÍMITE DIARIO ALCANZADO" : "") + "\n";
   s += "Pendiente: " + (g_pendingInfo == "" ? "ninguna" : g_pendingInfo) + "\n";
   s += "Posición: " + (g_positionInfo == "" ? "ninguna" : g_positionInfo) + "\n";
   s += "Última señal: " + g_lastSignalMsg;
   Comment(s);
  }

void CheckVersionChange()
  {
   if(g_isTester)
      return;
   string gv = "TN_BOT_VER_" + _Symbol + "_" + IntegerToString(InpMagic);
   double cur = StringToDouble(TN_VERSION);
   if(GlobalVariableCheck(gv))
     {
      double old = GlobalVariableGet(gv);
      if(MathAbs(old - cur) > 1e-9)
         LogWarn("Versión nueva del EA (" + DoubleToString(old, 2) + " -> " + TN_VERSION +
                 "). MT5 conserva los parámetros viejos: en Propiedades > Entradas pulsa 'Restablecer' (Por defecto) o vuelve a arrastrar el EA.");
     }
   GlobalVariableSet(gv, cur);
  }

string DeinitText(int r)
  {
   switch(r)
     {
      case REASON_PROGRAM:     return "el EA se detuvo a sí mismo";
      case REASON_REMOVE:      return "EA quitado del gráfico";
      case REASON_RECOMPILE:   return "EA recompilado";
      case REASON_CHARTCHANGE: return "cambio de símbolo o temporalidad";
      case REASON_CHARTCLOSE:  return "gráfico cerrado";
      case REASON_PARAMETERS:  return "parámetros cambiados";
      case REASON_ACCOUNT:     return "cambio de cuenta";
      case REASON_TEMPLATE:    return "plantilla aplicada";
      case REASON_INITFAILED:  return "falló la inicialización";
      case REASON_CLOSE:       return "terminal cerrada";
     }
   return "otro (" + IntegerToString(r) + ")";
  }

//+------------------------------------------------------------------+
//| OnInit                                                            |
//+------------------------------------------------------------------+
int OnInit()
  {
   g_isTester = (bool)MQLInfoInteger(MQL_TESTER);
   g_isVisual = (bool)MQLInfoInteger(MQL_VISUAL_MODE);
   g_tf       = (InpTF == PERIOD_CURRENT) ? (ENUM_TIMEFRAMES)_Period : InpTF;
   g_point    = SymbolInfoDouble(_Symbol, SYMBOL_POINT);
   g_tickSize = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
   g_digits   = (int)SymbolInfoInteger(_Symbol, SYMBOL_DIGITS);
   if(g_tickSize <= 0)
      g_tickSize = g_point;
   g_pip      = (InpPipSize > 0) ? InpPipSize : g_point * 10.0;
   g_hedging  = (AccountInfoInteger(ACCOUNT_MARGIN_MODE) == ACCOUNT_MARGIN_MODE_RETAIL_HEDGING);
   ZeroMemory(g_st);
   ArrayResize(g_posCache, 0);
   ArrayResize(g_track, 0);

   //--- validación de parámetros
   if(InpTPFinal_R <= 0 || InpTP1_R <= 0 || InpPartialAtPctTP1 <= 0 || InpPartialClosePct < 0 || InpPartialClosePct >= 100 ||
      InpSessStartHour < 0 || InpSessStartHour > 23 || InpSessEndHour < 0 || InpSessEndHour > 23 ||
      InpSessStartMin < 0 || InpSessStartMin > 59 || InpSessEndMin < 0 || InpSessEndMin > 59 ||
      (InpLotMode == TNLOT_FIJO && InpFixedLot <= 0))
     {
      Print("[TN ERROR] Parámetros inválidos: revisa TP, % de parcial (0-99), horas de sesión y lote.");
      return INIT_PARAMETERS_INCORRECT;
     }

   g_trade.SetExpertMagicNumber((ulong)InpMagic);
   g_trade.SetDeviationInPoints((ulong)InpSlippagePoints);
   g_trade.SetTypeFillingBySymbol(_Symbol);
   g_trade.SetMarginMode();
   g_trade.SetAsyncMode(false);
   g_trade.LogLevel(LOG_LEVEL_ERRORS);

   if(InpLogToFile && !g_isTester)
      FolderCreate("TN_BOT");

   g_wasConnected  = (bool)TerminalInfoInteger(TERMINAL_CONNECTED);
   g_discSince     = TimeLocal();
   g_wasTradeReady = (TradeBlockReason() == "");
   g_lastBarTime   = 0;
   g_needDailyRefresh = true;
   g_lastHeartbeat = TimeLocal();

   //--- resumen de configuración (sirve para confirmar que MT5 cargó los parámetros correctos)
   WriteLog("INICIO", StringFormat("TN_BOT v%s en %s %s | cuenta %s (%s) | %s | pip = %s",
                                   TN_VERSION, _Symbol, TFName(), IntegerToString(AccountInfoInteger(ACCOUNT_LOGIN)),
                                   AccountInfoString(ACCOUNT_SERVER), g_hedging ? "hedging" : "netting",
                                   DoubleToString(g_pip, g_digits)));
   WriteLog("INICIO", StringFormat("Lote: %s | Rango vela media: mín %.0f / máx %.0f pips | CRT: %s (barrido %s, cancelar al %.0f%%) | Parcial %.0f%% al %.0f%% del TP1 (%.1fR) | BE %s | TP final 1:%.1f",
                                   InpLotMode == TNLOT_FIJO ? "fijo " + Lots(InpFixedLot) :
                                   (InpLotMode == TNLOT_DINERO ? "riesgo " + Money(InpRiskMoney) : "riesgo " + DoubleToString(InpRiskPct, 2) + "%"),
                                   InpMinRangePips, InpMaxRangePips, InpUseCRT ? "sí" : "no", InpCRTRequireSweep ? "sí" : "no",
                                   InpCRTCancelPct, InpPartialClosePct, InpPartialAtPctTP1, InpTP1_R,
                                   InpMoveToBE ? "sí" : "no", InpTPFinal_R));
   WriteLog("INICIO", StringFormat("Sesión: %s %s | Spread máx %.1f pips | Máx entradas/día %d | Pérdida diaria máx %s",
                                   InpUseSession ? "solo" : "SIN filtro,", SessionLabel(), InpMaxSpreadPips,
                                   InpMaxTradesPerDay, InpMaxDailyLossMoney > 0 ? Money(InpMaxDailyLossMoney) : "sin límite"));

   string up = _Symbol;
   StringToUpper(up);
   if(StringFind(up, "XAU") < 0 && StringFind(up, "GOLD") < 0)
      LogWarn("Este EA fue diseñado para oro (XAUUSD). Revisa que los pips y rangos tengan sentido en " + _Symbol + ".");
   else if(InpPipSize <= 0 && MathAbs(g_pip - 0.1) > 1e-9)
      LogWarn("En este broker 1 pip de oro calculado = " + DoubleToString(g_pip, g_digits) +
              " (no 0.1). Si quieres que 60 pips = 6.00 dólares de precio, pon 'Tamaño de 1 pip' = 0.1.");

   if(InpOffsetMode == TNOFF_AUTO && g_isTester)
      LogWarn("Zona horaria automática no funciona en el probador: se usa la configuración manual.");
   if(!g_isTester)
     {
      int real = RealServerOffsetSec();
      int cfg  = ManualServerOffsetSec(TimeTradeServer());
      if(InpOffsetMode == TNOFF_MANUAL && real != cfg)
         LogWarn("ZONA HORARIA: configuraste el servidor en " + GMTLabel(cfg) + " pero el broker reporta " + GMTLabel(real) +
                 ". Revisa 'GMT del servidor en invierno' y la regla de horario de verano, o usa el modo Automático.");
      else
         LogInfo("Zona horaria del servidor verificada: " + GMTLabel(real) + ".");
     }
   LogSessionEquivalence();
   CheckVersionChange();

   LogInfo(StringFormat("Encontré %d pendiente(s) y %d posición(es) de este EA; quedan bajo gestión.", CountMyPendings(), CountMyPositions()));
   if(!g_wasTradeReady)
      LogWarn("Trading BLOQUEADO al iniciar: " + TradeBlockReason());

   EventSetTimer(1);
   return INIT_SUCCEEDED;
  }

//+------------------------------------------------------------------+
//| OnDeinit                                                          |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
  {
   EventKillTimer();
   PrintStats();
   WriteLog("FIN", "EA detenido: " + DeinitText(reason) + ". Las órdenes y posiciones abiertas se quedan en el servidor con su SL/TP.");
   Comment("");
  }

//+------------------------------------------------------------------+
//| OnTick                                                            |
//+------------------------------------------------------------------+
void OnTick()
  {
   if(!SymbolInfoTick(_Symbol, g_tick) || g_tick.bid <= 0 || g_tick.ask <= 0)
      return;
   if(g_needDailyRefresh || DayStart(TimeCurrent()) != g_dayStamp)
      RefreshDaily();

   ManagePendings();
   ManagePositions();
   UpdateDailyGuard();

   datetime bar0 = iTime(_Symbol, g_tf, 0);
   if(bar0 > 0 && bar0 != g_lastBarTime)
     {
      g_lastBarTime = bar0;
      CheckSignal(bar0);
     }
  }

//+------------------------------------------------------------------+
//| OnTimer: vigilancia de conexión, latido y panel (cada segundo)    |
//+------------------------------------------------------------------+
void OnTimer()
  {
   if(g_isTester && !g_isVisual)
      return;
   if(!g_isTester)
     {
      MonitorConnection();
      Heartbeat();
     }
   UpdatePanel();
  }

//+------------------------------------------------------------------+
//| OnTester: criterio personalizado para optimizar                   |
//| Devuelve el factor de beneficio por operación completa, o 0 si    |
//| hay menos de InpMinTradesTester operaciones.                      |
//+------------------------------------------------------------------+
double OnTester()
  {
   if(g_st.total < InpMinTradesTester)
      return 0.0;
   if(g_st.grossLoss <= 0)
      return (g_st.grossWin > 0) ? 10.0 : 0.0;
   return g_st.grossWin / g_st.grossLoss;
  }
//+------------------------------------------------------------------+
