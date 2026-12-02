#property strict
#property version "2.00"
#property description "Muzzy Trend EA V2"

#include <Trade/Trade.mqh>
CTrade trade;

input double RiskPercent = 1.0;
input int FastEMA = 20;
input int SlowEMA = 50;
input int ATRPeriod = 14;
input double ATRMultiplier = 2.0;
input double RewardRatio = 2.0;
input int MagicNumber = 20261202;

int fastHandle, slowHandle, atrHandle;
datetime lastBar = 0;

int OnInit()
{
   fastHandle = iMA(_Symbol, PERIOD_M15, FastEMA, 0, MODE_EMA, PRICE_CLOSE);
   slowHandle = iMA(_Symbol, PERIOD_M15, SlowEMA, 0, MODE_EMA, PRICE_CLOSE);
   atrHandle = iATR(_Symbol, PERIOD_M15, ATRPeriod);

   if(fastHandle == INVALID_HANDLE ||
      slowHandle == INVALID_HANDLE ||
      atrHandle == INVALID_HANDLE)
      return INIT_FAILED;

   trade.SetExpertMagicNumber(MagicNumber);
   return INIT_SUCCEEDED;
}

void OnDeinit(const int reason)
{
   IndicatorRelease(fastHandle);
   IndicatorRelease(slowHandle);
   IndicatorRelease(atrHandle);
}

void OnTick()
{
   datetime bar = iTime(_Symbol, PERIOD_M15, 0);
   if(bar == lastBar || bar == 0) return;
   lastBar = bar;

   if(PositionSelect(_Symbol)) return;

   double fast[], slow[], atr[];
   ArraySetAsSeries(fast, true);
   ArraySetAsSeries(slow, true);
   ArraySetAsSeries(atr, true);

   if(CopyBuffer(fastHandle, 0, 0, 3, fast) < 3) return;
   if(CopyBuffer(slowHandle, 0, 0, 3, slow) < 3) return;
   if(CopyBuffer(atrHandle, 0, 0, 3, atr) < 3) return;

   if(atr[1] <= 0) return;

   bool buySignal = fast[2] <= slow[2] && fast[1] > slow[1];
   bool sellSignal = fast[2] >= slow[2] && fast[1] < slow[1];

   if(!buySignal && !sellSignal) return;

   double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double point = SymbolInfoDouble(_Symbol, SYMBOL_POINT);

   double stopDistance = atr[1] * ATRMultiplier;
   double riskMoney = AccountInfoDouble(ACCOUNT_BALANCE)
                      * RiskPercent / 100.0;

   double tickSize = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
   double tickValue = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE);

   if(tickSize <= 0 || tickValue <= 0 || point <= 0) return;

   double lossPerLot = (stopDistance / tickSize) * tickValue;
   if(lossPerLot <= 0) return;

   double volume = riskMoney / lossPerLot;

   double minLot = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
   double maxLot = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX);
   double step = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);

   volume = MathFloor(volume / step) * step;
   volume = MathMin(volume, maxLot);

   if(volume < minLot) return;

   int digits = (int)SymbolInfoInteger(_Symbol, SYMBOL_DIGITS);

   if(buySignal)
   {
      double sl = NormalizeDouble(ask - stopDistance, digits);
      double tp = NormalizeDouble(ask + stopDistance * RewardRatio, digits);
      trade.Buy(volume, _Symbol, 0, sl, tp, "Muzzy Trend Buy");
   }

   if(sellSignal)
   {
      double sl = NormalizeDouble(bid + stopDistance, digits);
      double tp = NormalizeDouble(bid - stopDistance * RewardRatio, digits);
      trade.Sell(volume, _Symbol, 0, sl, tp, "Muzzy Trend Sell");
   }
}
