"""Builds the two Tableau source files (ZIP and county) from the SAS exports only."""
import pandas as pd, numpy as np, pathlib
R=pathlib.Path(__file__).resolve().parents[1]; E=R/'exports'
r=lambda f,**k: pd.read_csv(E/f,dtype={'zip':str,'version':str},**k)
m=r('dim_measure.csv').set_index('pqi'); y=r('dim_year.csv').set_index('year'); z=r('dim_zip.csv').set_index('zip')
keep=m.index[m.in_latest_year==1]
f=r('zip_funnel_2023.csv'); t=r('fact_pqi_zip.csv'); t=t[t.pqi.isin(keep)&(t.zip!='Statewide')]; c=r('fact_pqi_county.csv'); c=c[c.pqi.isin(keep)]
print(len(t),len(f),len(c)); print(f.columns.tolist())
t=t.merge(f[['zip','pqi','pop']],on=['zip','pqi'],how='left'); n=np.floor(t.observed*t['pop']/1e5+.5)
hide=n.between(1,10); print('trend rows hidden',hide.sum(),'share',hide.mean())

D=R/'tableau/data'; D.mkdir(parents=True,exist_ok=True)
t['flag']=np.select([t['pop'].isna()|(t['pop']==0),hide,n<20],['Not tested','Suppressed','Unreliable'],'OK')
g=f.set_index(['zip','pqi']); b=t.year==2023; k=pd.MultiIndex.from_frame(t.loc[b,['zip','pqi']]); print('2023 flags that differ from SAS',(t.loc[b,'flag'].values!=g.loc[k].reliability.values).sum())
nm=t.zip.map(z.county); boro=t.zip.map(z.borough)
bo=lambda x: 'the Bronx' if x=='Bronx' else x
bad=t.flag=='Suppressed'

A=t[~bad|b].merge(f[['zip','pqi','approx_obs','approx_exp','funnel_result_adj']].assign(year=2023),on=['zip','year','pqi'],how='left')
S=A.flag=='Suppressed'; area=A.zip.map(z.borough.fillna(z.county+' County')).replace('Bronx','the Bronx')
Z=pd.DataFrame({'ZIP code':A.zip,'Year':A.year,'Measure':A.pqi.map(m.measure),'Area':area,'Rate':A.observed.round(0).mask(S),'Expected rate':A.expected.round(0),'Ratio':A.oe_ratio.round(2).mask(S),'Approx stays':A.approx_obs,'Expected stays':A.approx_exp.round(1),
 'Reliability':A.flag,'Funnel result':A.funnel_result_adj.mask(S,'Suppressed')})
Z['Expected rate']=Z['Expected rate'].where(Z.Year==2023)
Z['Ratio']=Z['Ratio'].mask(Z.Year==2014)   # the state's 2014 expected rates by ZIP look wrong; see docs/SOURCES.md
ph=A.pqi.map(f.groupby('pqi').phi.first().clip(lower=1)); ex=A.approx_exp.where(A.approx_exp>=5)
for nme,k,sg in (('Upper 99.8% limit',3.0902,1),('Upper 95% limit',1.96,1),('Lower 95% limit',1.96,-1),('Lower 99.8% limit',3.0902,-1)): Z[nme]=((1+sg*k*np.sqrt(ph)/(2*np.sqrt(ex))).clip(lower=0)**2).round(2)
C=pd.DataFrame({'County':c.borough.fillna(c.county).replace('Statewide','New York State'),'Region':c.region,'Year':c.year,'Measure':c.pqi.map(m.measure),'Rate':c.observed.round(0),'Expected rate':c.expected.round(0),'Ratio':c.oe_ratio.round(2),'Software version':c.year.map(y.version).str.replace('v','')})
# The limit curves and SAS's widened labels are the same test: a z score on the square-root scale, divided by the square root of
# each measure's overdispersion factor. A label can differ from its curve only because the file is rounded to two decimals.
for name,d in (('zip',Z),('county',C)):
    with pd.ExcelWriter(D/f'atlas_{name}.xlsx',engine='xlsxwriter') as w: d.to_excel(w,sheet_name=name,index=False)
    print(name,len(d),round((D/f'atlas_{name}.xlsx').stat().st_size/1e6,1),'MB')
print(Z.isna().sum().to_string()); print(Z[(Z.Year==2023)&(Z.Measure=='Overall composite')]['Funnel result'].value_counts())
