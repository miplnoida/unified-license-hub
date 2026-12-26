from o1 import *
async def main(b):
    c,p=await login(b,"A"); await act(p,1,"Return for Correction","Please give the full registered name of the bank, including the word Limited.","T04-03-A-returned")
run(main)
