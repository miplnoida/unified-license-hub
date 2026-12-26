import os,zipfile,random
from reportlab.lib.pagesizes import A4
from reportlab.platypus import SimpleDocTemplate,Paragraph,Spacer,Table,TableStyle
from reportlab.lib.styles import getSampleStyleSheet
from reportlab.lib import colors
import docx,openpyxl
from PIL import Image,ImageDraw
A='/tmp/pack/Files to accept/';R='/tmp/pack/Files to refuse/'
for d in(A,R): os.makedirs(d,exist_ok=True)
S=getSampleStyleSheet(); C='Soufriere Credit Services Ltd'; AD='Unit 2, 18 Harbour View Road, Castries LC01 101, Saint Lucia'
def pdf(n,title,paras,table=None):
  e=[Paragraph(C,S['Heading2']),Paragraph(AD,S['Normal']),Spacer(1,14),Paragraph(title,S['Title'])]+[x for p in paras for x in(Paragraph(p,S['BodyText']),Spacer(1,6))]
  if table:
    t=Table(table,hAlign='LEFT'); t.setStyle(TableStyle([('GRID',(0,0),(-1,-1),.4,colors.grey),('BACKGROUND',(0,0),(-1,0),colors.HexColor('#14213D')),('TEXTCOLOR',(0,0),(-1,0),colors.white),('FONTSIZE',(0,0),(-1,-1),9)])); e.append(t)
  SimpleDocTemplate(A+n,pagesize=A4,title=title).build(e)
def word(n,title,paras,table=None):
  d=docx.Document(); d.add_heading(title,1); d.add_paragraph(C+' | '+AD)
  for p in paras: d.add_paragraph(p)
  if table:
    t=d.add_table(rows=0,cols=len(table[0])); t.style='Table Grid'
    for r in table:
      c=t.add_row().cells
      for i,x in enumerate(r): c[i].text=str(x)
  d.save(A+n)
def xls(n,sheet,rows):
  w=openpyxl.Workbook(); s=w.active; s.title=sheet
  for r in rows: s.append(r)
  for c in 'ABCDEFGH': s.column_dimensions[c].width=24
  w.save(A+n)
pdf('01-payment-advice-0418.pdf','Payment advice',['Bank of Saint Lucia, Castries branch','Payment reference: BSL-20261228-0418','Payer: Corinne Baptiste for '+C,'Payment method: bank transfer. Value date: 28 December 2026.','Purpose: licence application fee, XCD 10.00'])
pdf('02-payment-advice-0419.pdf','Payment advice',['Bank of Saint Lucia, Castries branch','Payment reference: BSL-20261229-0419','Payer: Jerome Alcide for '+C,'Payment method: bank transfer. Value date: 29 December 2026.','Purpose: licence renewal fee, XCD 25.00'])
pdf('03-authorisation-letter.pdf','Letter of authorisation',['To: The Licensing Department','We authorise the person named in the request to access the institution’s account on the regulatory portal and to act for the institution within the role requested.','Signed: Jerome Alcide, Managing Director','Date: 28 December 2026'])
pdf('04-board-resolution-primary-user.pdf','Resolution of the Board of Directors',['At a meeting held on 21 December 2026 the Board resolved to change the institution’s Primary User on the regulatory portal.','The outgoing Primary User will hand over all open filings on the effective date.','Signed: Marcia Joseph, Company Secretary'])
pdf('05-certificate-of-incorporation.pdf','Certificate of incorporation',['Company name: '+C,'Company registration number: 2021/C077','Date of incorporation: 14 May 2021','Registered office: '+AD])
pdf('06-lease-agreement-micoud-street.pdf','Lease agreement',['Premises: Suite 4, 22 Micoud Street, Castries LC04 101, Saint Lucia','Lessee: '+C,'Term: five years from 15 January 2027','Signed by both parties on 18 December 2026'])
pdf('07-share-transfer-form.pdf','Share transfer form',['Transferor: Anselm Joseph','Transferee: Lucius Emmanuel','Interest transferred: 15.00 per cent of issued ordinary shares','Date of transfer: 15 December 2026'])
word('08-curriculum-vitae-lucien-charlery.docx','Curriculum vitae: Lucien Charlery',['Date of birth: 1979-03-12. Nationality: Saint Lucian.','2018 to 2026: Chief Risk Officer, regional credit institution, Castries.','2010 to 2018: Senior Credit Manager, Vieux Fort.','Qualifications: MSc Finance, University of the West Indies, 2009; Certified Risk Professional, 2014.'])
pdf('09-bank-reference-letter.pdf','Bank reference',['Lucien Charlery has held accounts with this bank since 2011. All accounts have been conducted satisfactorily.','Issued by the Castries branch on 20 December 2026.'])
B=[['Item (XCD)','31 December 2025'],['Cash and balances with banks','1,450,000.00'],['Gross loans and advances','8,400,000.00'],['Other assets','2,150,000.00'],['Total assets','12,000,000.00'],['Deposits and borrowings','9,300,000.00'],['Other liabilities','700,000.00'],['Total liabilities','10,000,000.00'],['Total equity','2,000,000.00']]
pdf('10-audited-financial-statements-2025.pdf','Statement of financial position, 31 December 2025',['Total assets of XCD 12,000,000.00 equal total liabilities of XCD 10,000,000.00 plus total equity of XCD 2,000,000.00.'],B)
xls('11-quarterly-return-working-paper.xlsx','2026-Q4',[['Line','Amount (XCD)'],['Total assets',12000000],['Total liabilities',10000000],['Total equity',2000000],['Gross loans and advances',8400000],['Non-performing loans',336000],['Non-performing loan ratio','=B6/B5']])
xls('12-loan-portfolio-listing.xlsx','Loans',[['Account','Borrower type','Balance (XCD)','Days in arrears','Classification']]+[[f'LN-{1040+i}','Household' if i%3 else 'Small business',45000+i*1750,[0,0,12,34,95,120][i%6],['Performing','Performing','Performing','Watch','Substandard','Substandard'][i%6]] for i in range(40)])
word('13-arrears-procedure.docx','Arrears classification procedure',['Accounts are reviewed on the last working day of each month.','Accounts more than 90 days in arrears are classified as non-performing on the same day.','The Credit Manager signs the monthly review.'])
word('14-corrective-action-plan.docx','Corrective action plan',['Finding: loans over 90 days in arrears classified as performing.'],[['Step','Responsible','Due'],['Reclassify the seven accounts','Credit Manager','2027-01-15'],['Book the additional provisions','Chief Financial Officer','2027-01-31'],['Start the signed monthly review','Credit Manager','2027-01-31']])
pdf('15-monthly-compliance-report.pdf','Monthly compliance report, December 2026',['All seven accounts were reclassified. Additional provisions of XCD 84,000.00 were booked.','The December arrears review was signed by the Credit Manager on 24 December 2026.'])
pdf('16-court-record-extract.pdf','Extract of court record',['High Court of Justice, Saint Lucia. Civil matter 2021/0187.','Judgment entered on 9 June 2021 and satisfied in full on 14 September 2021.'])
pdf('17-loan-statement-baptiste.pdf','Loan statement: Marlon Baptiste',['Account LN-1187. An administration fee of XCD 180.00 was charged on 5 July 2026.','The signed loan agreement of 3 February 2025 does not list this fee.'])
pdf('18-fee-schedule-july-2026.pdf','Schedule of fees effective 1 July 2026',['Loan administration fee: XCD 180.00 per account.','No variation notice was sent to existing borrowers.'])
pdf('19-inspection-notice-response.pdf','Response to information request',['The loan portfolio listing at 30 November 2026 is attached. Collateral values are as at the latest valuation date.'])
pdf('20-revised-lease-agreement.pdf','Lease agreement, revised schedule',['Schedule 2 is replaced. The monthly rent is XCD 6,850.00 from 15 January 2027. All other terms are unchanged.'])
im=Image.new('RGB',(1200,800),'#C9D6DF'); d=ImageDraw.Draw(im); d.rectangle((200,250,1000,700),fill='#F0E6D2',outline='#14213D',width=6); d.polygon([(160,250),(1040,250),(600,90)],fill='#8C2F39'); [d.rectangle((280+i*170,340,390+i*170,460),fill='#33658A') for i in range(4)]; d.rectangle((560,540,660,700),fill='#4A3728'); im.save(A+'21-office-front.jpg',quality=88)
im2=Image.new('RGB',(600,600),'white'); d=ImageDraw.Draw(im2); d.ellipse((190,110,410,330),fill='#8D5524'); d.pieslice((90,340,510,840),180,360,fill='#14213D'); im2.save(A+'22-profile-photo.png')
open(R+'90-notes.txt','w').write('Meeting notes, 21 December 2026.\n')
with zipfile.ZipFile(R+'91-supporting-papers.zip','w') as z: z.write(A+'05-certificate-of-incorporation.pdf','certificate.pdf')
im2.resize((200,200)).save(R+'92-logo.gif')
open(R+'93-renamed-text-file.pdf','w').write('This is a plain text file whose name was changed to end in .pdf.\n')
b=open(A+'05-certificate-of-incorporation.pdf','rb').read()
open(R+'94-scan-over-20-mb.pdf','wb').write(b+b'\n%'+b' '*(21*1024*1024))
j=open(A+'21-office-front.jpg','rb').read(); open(R+'95-photo-over-5-mb.jpg','wb').write(j+b'\0'*(6*1024*1024))
open(R+'96-scan-over-10-mb.pdf','wb').write(b+b'\n%'+b' '*(11*1024*1024))
for r,_,f in os.walk('/tmp/pack'):
  for x in sorted(f): print(os.path.getsize(r+'/'+x),x)
