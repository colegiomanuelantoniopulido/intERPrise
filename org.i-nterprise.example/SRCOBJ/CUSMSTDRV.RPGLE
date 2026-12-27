     h main(CUSMSTDRV) Copyright('� TEMBO Technologies (Pty) Ltd.')
     h dftactgrp(*no) actgrp(*new) bnddir('EXPSRV') usrprf(*owner)
     h aut(*use) extbinint(*yes) option(*nodebugio) debug
      *===============================================================
     d CUSMSTDRV       pr                  extpgm('CUSMSTDRV')
     d  InpPtr                         *   const
     d  OutPtr                         *   const
      *===============================================================
      /copy SRCCPY,ERR00                         Clear Current Message Queue
      /copy SRCCPY,ERR03                         Move *DIAG and Resend *ESCAPE Messages
      /copy SRCCPY,ERR11                         Send *ESCAPE Message
      /copy SRCCPY,CMD                           Execute Command - Processor
      *===============================================================
     d Initialize      pr
      *===============================================================
     d Identify        pr             3    extproc('DRVSRV@04A')
     d ErrorResp       pr                  extproc('DRVSRV@04B')
      *===============================================================
     d Filter          pr                  extproc('CUSMST@01A')
     d AddCus          pr                  extproc('CUSMST@02A')
     d UpdCus          pr                  extproc('CUSMST@02B')
     d DltCus          pr                  extproc('CUSMST@02C')
     d DspCus          pr                  extproc('CUSMST@02D')
      *===============================================================
      /copy SRCCPY,CUSMSTF@                      IOS [PLKR] import
      *===============================================================
     d IDP             s               *   import
     d IDLen           s             10i 0 based(IDP)
     d InpDataP        s               *   import
     d InpData         s           4096    based(InpDataP)
      *===============================================================
     d ODP             s               *   import
     d ODLen           s             10i 0 based(ODP)
     d OutDataP        s               *   import
     d OutData         s           4096    based(OutDataP)
      *===============================================================
      *& Mainline <<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<
      *===============================================================
     p CUSMSTDRV       b
     d                 pi
     d  InpPtr                         *   const
     d  OutPtr                         *   const
      *====================================================
      /free
       //==================================================
       Cmd('STRCMTCTL *CHG');
       Initialize();
       //==================================================
       IDP = InpPtr;
       InpDataP = IDP + 4;
       ODP = OutPtr;
       OutDataP = ODP + 4;
       //==================================================
       monitor;
          //===============================================
          ERR00();
          CUSMSTF@('FO');
          //===============================================
          Process();
          //===============================================
       on-error;
          ErrorResp();
       endmon;
       //?==================================================
      /end-free
     p                 e
      *===============================================================
      * Process Request <<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<
      *===============================================================
     p Process         b
      *====================================================
     d Action          s              3
      *====================================================
      /free
       //==================================================
       monitor;
          //===============================================
          Action = Identify();
          //===============================================
          select;
              when Action = 'Flt';
                   Filter();
              when Action = 'Add';
                   AddCus();
              when Action = 'Upd';
                   UpdCus();
              when Action = 'Dlt';
                   DltCus();
              when Action = 'Dsp';
                   DspCus();
          endsl;
          //===============================================
       on-error;
          ERR03();
       endmon;
       //==================================================
      /end-free
     p                 e
      *?==============================================================
