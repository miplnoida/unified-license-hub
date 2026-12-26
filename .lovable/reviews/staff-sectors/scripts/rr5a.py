from rr3 import *
async def main(b):
    c,p=await login(b,"admin"); await act(p,"r4","Return for Correction","Please correct the street number in the mailing address."); await shot(p,"T03-01-A-r4-returned")
run(main)
