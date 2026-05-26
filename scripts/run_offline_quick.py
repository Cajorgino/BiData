#!/usr/bin/env python3
"""Offline mirror of etl.usp_RunFullPipeline."""
from __future__ import annotations
import argparse
from datetime import timedelta
from pathlib import Path
import numpy as np
import pandas as pd
BASE_CARDS = {"Card $20","Card $40","Card $70","Card $90"}
OFFERS = {"Offer $25","Offer $50","Offer $90","Offer $130"}
UPLIFT = {"Offer $25":5,"Offer $50":10,"Offer $90":20,"Offer $130":40}
def date_key(dt): return (dt.dt.year*10000+dt.dt.month*100+dt.dt.day).astype(int)
def build_dim_date(tx):
    mn,mx=tx.Timestamp.min().date(),tx.Timestamp.max().date()
    days=pd.date_range(mn-timedelta(7),mx+timedelta(7),freq="D")
    df=pd.DataFrame({"CalendarDate":days})
    df["DateKey"]=date_key(pd.to_datetime(df.CalendarDate))
    df["Year"]=df.CalendarDate.dt.year.astype(int)
    df["Month"]=df.CalendarDate.dt.month.astype(int)
    df["DayOfWeek"]=df.CalendarDate.dt.weekday+1
    df["WeekStartDate"]=df.CalendarDate-pd.to_timedelta(df.DayOfWeek-1,unit="D")
    df["MonthStartDate"]=df.CalendarDate.values.astype("datetime64[M]")
    return df
def map_period(dk,grain,dim):
    d=dim.set_index("DateKey")
    return dk.map(d.CalendarDate if grain=="D" else d.WeekStartDate if grain=="W" else d.MonthStartDate)
def build_fact_sale(sales,dl,dc):
    s=sales.sort_values(["LocationId","CustomerId","Timestamp","ProductName","ProductValue"]).copy()
    s["SaleRankAtLocation"]=s.groupby(["LocationId","CustomerId"]).cumcount()+1
    s["ChargeType"]=np.where(s.SaleRankAtLocation==1,"INITIAL","RECHARGE")
    s["IsUpsellEligible"]=s.ProductName.isin(BASE_CARDS)
    s["IsUpsellChosen"]=s.ProductName.isin(OFFERS)
    s["UpliftAmount"]=s.ProductName.map(UPLIFT).fillna(0)
    s["DateKey"]=date_key(s.Timestamp)
    return s.merge(dl,on="LocationId").merge(dc,on="CustomerId")
def build_fact_play(plays,dl,dc):
    p=plays.copy(); p["GameId"]=p.GameId.fillna(-1).astype(int); p["MachineId"]=p.MachineId.fillna(-1).astype(int)
    p["DateKey"]=date_key(p.Timestamp)
    return p.merge(dl,on="LocationId").merge(dc,on="CustomerId")
def build_customer_daily(sale,play):
    sd=sale.groupby(["LocationKey","CustomerKey","DateKey"],group_keys=False).apply(lambda g: pd.Series({
        "DailySpend":g.ProductValue.sum(),"HasSaleFlag":1,
        "HasRechargeSaleFlag":int((g.ChargeType=="RECHARGE").any()),
        "HasInitialSaleFlag":int((g.ChargeType=="INITIAL").any()),
        "HasUpsellSaleFlag":int(g.IsUpsellChosen.any())}),include_groups=False).reset_index()
    pp=play.groupby(["LocationKey","CustomerKey","DateKey"]).size().reset_index(name="HasPlayFlag"); pp["HasPlayFlag"]=1
    keys=pd.concat([sd[["LocationKey","CustomerKey","DateKey"]],pp[["LocationKey","CustomerKey","DateKey"]]]).drop_duplicates()
    out=keys.merge(sd,how="left").merge(pp,how="left"); out["VisitFlag"]=1
    for c in ["HasSaleFlag","HasPlayFlag","HasRechargeSaleFlag","HasInitialSaleFlag","HasUpsellSaleFlag"]:
        out[c]=out[c].fillna(0).astype(int)
    return out
def returning_customers(visits,grain,dim_date):
    cal=dim_date.set_index("DateKey").CalendarDate; rec=[]
    for (lk,ck),g in visits.groupby(["LocationKey","CustomerKey"]):
        dates=sorted({cal[k] for k in g.DateKey}); ds=set(dates)
        for d in dates:
            if d+timedelta(1) in ds:
                dk=next(k for k in g.DateKey if cal[k]==d)
                rec.append((lk,map_period(pd.Series([dk]),grain,dim_date).iloc[0])); break
    if not rec: return pd.DataFrame(columns=["LocationKey","PeriodStartDate","ReturningCustomers"])
    r=pd.DataFrame(rec,columns=["LocationKey","PeriodStartDate"])
    return r.groupby(["LocationKey","PeriodStartDate"]).size().reset_index(name="ReturningCustomers")
def build_period_kpi(grain,sale,play,visits,dim_date):
    act=pd.concat([sale[["LocationKey","CustomerKey","DateKey"]],play[["LocationKey","CustomerKey","DateKey"]]])
    act["PeriodStartDate"]=map_period(act.DateKey,grain,dim_date)
    ret=returning_customers(visits,grain,dim_date)
    sale=sale.copy(); sale["PeriodStartDate"]=map_period(sale.DateKey,grain,dim_date)
    play=play.copy(); play["PeriodStartDate"]=map_period(play.DateKey,grain,dim_date)
    rows=[]
    for (lk,ps),_ in act.groupby(["LocationKey","PeriodStartDate"]):
        sp=sale[(sale.LocationKey==lk)&(sale.PeriodStartDate==ps)]
        pp=play[(play.LocationKey==lk)&(play.PeriodStartDate==ps)]
        uc=act[(act.LocationKey==lk)&(act.PeriodStartDate==ps)].CustomerKey.nunique()
        rc=int(ret[(ret.LocationKey==lk)&(ret.PeriodStartDate==ps)].ReturningCustomers.sum() if len(ret) else 0)
        rows.append({"LocationKey":lk,"PeriodGrain":grain,"PeriodStartDate":ps,"UniqueCustomers":uc,"TotalPlays":len(pp),
            "TotalSpend":sp.ProductValue.sum(),"TotalInitialChargeSpend":sp.loc[sp.ChargeType=="INITIAL","ProductValue"].sum(),
            "TotalRechargeSpend":sp.loc[sp.ChargeType=="RECHARGE","ProductValue"].sum(),"RechargeSaleCount":int((sp.ChargeType=="RECHARGE").sum()),
            "CustomersWithSale":sp.CustomerKey.nunique(),"CustomersWithPlay":pp.CustomerKey.nunique(),
            "CustomersWithRecharge":sp.loc[sp.ChargeType=="RECHARGE","CustomerKey"].nunique(),
            "CustomersWithInitialInPeriod":sp.loc[sp.ChargeType=="INITIAL","CustomerKey"].nunique(),
            "ReturningCustomers":rc,"ActiveGames":pp.GameId.nunique() if len(pp) else 0,"ActiveMachines":pp.MachineId.nunique() if len(pp) else 0})
    df=pd.DataFrame(rows)
    df["ReturningCustomerRate"]=df.ReturningCustomers/df.UniqueCustomers.replace(0,np.nan)
    df["RechargeRate"]=df.CustomersWithRecharge/df.CustomersWithSale.replace(0,np.nan)
    return df
def build_upsell_daily(sale):
    rows=[]
    for (lk,dk),g in sale.groupby(["LocationKey","DateKey"]):
        elig=g.IsUpsellEligible|g.IsUpsellChosen
        cust=g.groupby("CustomerKey").agg(HasUpsell=("IsUpsellChosen","max"),Spend=("ProductValue","sum"),
            TellerUpsell=("IsUpsellChosen",lambda s:int((s&(g.loc[s.index,"ProductPos"]=="Teller")).any())),
            KioskUpsell=("IsUpsellChosen",lambda s:int((s&(g.loc[s.index,"ProductPos"]=="Kiosk")).any())))
        rows.append({"LocationKey":lk,"DateKey":dk,"NonUpsellSpend":g.loc[~g.IsUpsellChosen,"ProductValue"].sum(),
            "UpsellSpend":g.loc[g.IsUpsellChosen,"ProductValue"].sum(),"TotalUplift":g.UpliftAmount.sum(),
            "EligibleSaleCount":int(elig.sum()),"UpsellChosenSaleCount":int(g.IsUpsellChosen.sum()),
            "EligibleTellerSaleCount":int((elig&(g.ProductPos=="Teller")).sum()),
            "UpsellTellerSaleCount":int((g.IsUpsellChosen&(g.ProductPos=="Teller")).sum()),
            "EligibleKioskSaleCount":int((elig&(g.ProductPos=="Kiosk")).sum()),
            "UpsellKioskSaleCount":int((g.IsUpsellChosen&(g.ProductPos=="Kiosk")).sum()),
            "TellerUplift":g.loc[g.ProductPos=="Teller","UpliftAmount"].sum(),"KioskUplift":g.loc[g.ProductPos=="Kiosk","UpliftAmount"].sum(),
            "CustomersWithSale":g.CustomerKey.nunique(),"CustomersWithUpsell":int(cust.HasUpsell.sum()),
            "CustomersNonUpsellOnly":int((~cust.HasUpsell.astype(bool)).sum()),"CustomersUpsell":int(cust.HasUpsell.sum()),
            "TellerUpsellCustomerCount":int(cust.TellerUpsell.sum()),"KioskUpsellCustomerCount":int(cust.KioskUpsell.sum())})
    return pd.DataFrame(rows)
def main():
    loc=pd.read_parquet(r"C:\Users\ca_jo\Downloads\Locations (1).parquet")
    tx=pd.read_parquet(r"C:\Users\ca_jo\Downloads\Transactions (1).parquet"); tx.Timestamp=pd.to_datetime(tx.Timestamp)
    dl=loc.copy(); dl["LocationKey"]=np.arange(1,len(dl)+1)
    dc=pd.DataFrame({"CustomerId":tx.CustomerId.unique()}); dc["CustomerKey"]=np.arange(1,len(dc)+1)
    dd=build_dim_date(tx); sales=tx[(tx.Type=="SALE")&tx.ProductName.notna()&tx.ProductValue.notna()].copy(); plays=tx[tx.Type=="PLAY"].copy()
    sale=build_fact_sale(sales,dl,dc); play=build_fact_play(plays,dl,dc); visits=build_customer_daily(sale,play)
    kpi=pd.concat([build_period_kpi(g,sale,play,visits,dd) for g in ("D","W","M")],ignore_index=True)
    up=build_upsell_daily(sale)
    out=Path(r"c:\Users\ca_jo\Desktop\BiData\export\rpt"); out.mkdir(parents=True,exist_ok=True)
    kpi.to_parquet(out/"FactLocationPeriodKpi.parquet",index=False); up.to_parquet(out/"FactUpsellDaily.parquet",index=False)
    conv=up.UpsellChosenSaleCount.sum()/up.EligibleSaleCount.sum()
    ret=kpi[kpi.PeriodGrain=="D"].groupby("LocationKey").ReturningCustomerRate.mean()
    print("PeriodGrain counts:",kpi.PeriodGrain.value_counts().to_dict())
    print("Upsell conversion:",f"{conv:.2%}"); print("Avg returning rate:",f"{ret.mean():.2%}")
    print("Export:",out)
if __name__=="__main__": main()
