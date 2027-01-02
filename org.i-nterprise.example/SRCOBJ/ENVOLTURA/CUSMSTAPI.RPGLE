     h dftactgrp(*no) actgrp(*caller)

     d CUSMSTDRV       pr                  extpgm('CUSMSTDRV')
     d  InpPtr                         *   const
     d  OutPtr                         *   const

     d InpBuf_t        ds                  qualified template
     d  IDLen                        10i 0
     d  InpData                    4096a

     d OutBuf_t        ds                  qualified template
     d  ODLen                        10i 0
     d  OutData                    4096a

     d CUSMSTAPI       pr                  extpgm('CUSMSTAPI')
     d  InpBuf                             likeds(InpBuf_t)
     d  OutBuf                             likeds(OutBuf_t)

     d CUSMSTAPI       pi
     d  InpBuf                             likeds(InpBuf_t)
     d  OutBuf                             likeds(OutBuf_t)

     d pInp            s               *
     d pOut            s               *
      /free
       pInp = %addr(InpBuf);
       pOut = %addr(OutBuf);
       CUSMSTDRV(pInp : pOut);
       *inlr = *on;
      /end-free
