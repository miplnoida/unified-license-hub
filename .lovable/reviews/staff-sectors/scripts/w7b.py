from q1 import *
async def main(b):
    c,p=await login(b,"sup"); await assign(p,7,"Avery")
run(main)
