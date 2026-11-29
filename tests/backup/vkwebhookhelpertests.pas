{$mode objfpc}{$H+}{$J-}

unit VKWebhookHelperTests;

interface

uses
  Classes, SysUtils, fpcunit, testregistry, fpjson, jsonparser,
  VKTypes, VKBotFramework, VKWebhookHelper, VKBotFrameworkMocks
  ;

type
  { TVKWebhookHelperTests }
  TVKWebhookHelperTests = class(TTestCase)
  private
    fBot: TMockVKBot;
    fHandlerCalled: Boolean;
    fMessageText: string;
    fCommandExecuted: Boolean;
    
    procedure HandleMessage(const aMsg: TVKMessage);
    procedure HandleStartCommand(const aMsg: TVKMessage; const aArgs: TStringArray);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    { Basic functionality }
    procedure TestHandleVKWebhook_ConfirmationRequest;
    procedure TestHandleVKWebhook_ConfirmationWithCustomCode;
    procedure TestHandleVKWebhook_MessageNewEvent;
    procedure TestHandleVKWebhook_ReturnsOKForValidEvent;
    
    { Validation }
    procedure TestHandleVKWebhook_ValidRequestWithoutSecret;
    procedure TestHandleVKWebhook_ValidRequestWithMatchingSecret;
    procedure TestHandleVKWebhook_RejectWrongSecret;
    
    { Error handling }
    procedure TestHandleVKWebhook_InvalidJSON;
    procedure TestHandleVKWebhook_EmptyRequestBody;
    procedure TestHandleVKWebhook_MissingTypeField;
    procedure TestHandleVKWebhook_MissingObjectField;
    
    { Integration with bot }
    procedure TestHandleVKWebhook_CommandExecution;
    procedure TestHandleVKWebhook_MessageHandlerExecution;
    procedure TestHandleVKWebhook_MultipleConsecutiveCalls;
    
    { Response structure }
    procedure TestHandleVKWebhook_ResponseStructure;
    procedure TestHandleVKWebhook_HTTPStatusCodes;
  end;

implementation

{ Helper function to create webhook JSON }
function MakeWebhookJSON(const aType, aObjectJSON: string; 
  const aSecret: string = ''): string;
begin
  if aSecret <> '' then
    Result := Format('{"type":"%s","object":%s,"secret":"%s"}',
      [aType, aObjectJSON, aSecret])
  else
    Result := Format('{"type":"%s","object":%s}', [aType, aObjectJSON]);
end;

{ TVKWebhookHelperTests }

procedure TVKWebhookHelperTests.SetUp;
begin
  fBot := TMockVKBot.Create('test_token', 123456);
  fBot.MockClient.SetDefaultResponse('{"response":{"message_id":1}}');
  fHandlerCalled := False;
  fMessageText := '';
  fCommandExecuted := False;
end;

procedure TVKWebhookHelperTests.TearDown;
begin
  fBot.Free;
end;

procedure TVKWebhookHelperTests.HandleMessage(const aMsg: TVKMessage);
begin
  fHandlerCalled := True;
  fMessageText := aMsg.Text;
end;

procedure TVKWebhookHelperTests.HandleStartCommand(const aMsg: TVKMessage; 
  const aArgs: TStringArray);
begin
  fCommandExecuted := True;
  aMsg.Reply('Hello from start command!');
end;

{ --- Basic functionality tests --- }

procedure TVKWebhookHelperTests.TestHandleVKWebhook_ConfirmationRequest;
var
  aResult: TVKWebhookResult;
begin
  aResult := HandleVKWebhook(
    '{"type":"confirmation"}',
    fBot,
    'my_confirmation_code',
    ''
  );
  
  CheckEquals(200, aResult.StatusCode, 'Confirmation should return 200');
  CheckEquals('my_confirmation_code', aResult.ResponseText, 
    'Should return confirmation code');
end;

procedure TVKWebhookHelperTests.TestHandleVKWebhook_ConfirmationWithCustomCode;
var
  aResult: TVKWebhookResult;
begin
  aResult := HandleVKWebhook(
    '{"type":"confirmation"}',
    fBot,
    'custom_abc_123'
  );
  
  CheckEquals('custom_abc_123', aResult.ResponseText);
end;

procedure TVKWebhookHelperTests.TestHandleVKWebhook_MessageNewEvent;
var
  aResult: TVKWebhookResult;
  aRequestBody: string;
begin
  fBot.AddMessageHandler(@HandleMessage);
  
  aRequestBody := MakeWebhookJSON('message_new',
    '{"message":{"text":"Test message","peer_id":12345,"from_id":67890}}');
  
  aResult := HandleVKWebhook(aRequestBody, fBot, 'confirm_code');
  
  CheckEquals(200, aResult.StatusCode);
  CheckEquals('ok', aResult.ResponseText);
  CheckTrue(fHandlerCalled, 'Message handler should be called');
  CheckEquals('Test message', fMessageText);
end;

procedure TVKWebhookHelperTests.TestHandleVKWebhook_ReturnsOKForValidEvent;
var
  aResult: TVKWebhookResult;
begin
  aResult := HandleVKWebhook(
    MakeWebhookJSON('group_join', '{"user_id":999}'),
    fBot,
    'code'
  );
  
  CheckEquals(200, aResult.StatusCode);
  CheckEquals('ok', aResult.ResponseText);
end;

{ --- Validation tests --- }

procedure TVKWebhookHelperTests.TestHandleVKWebhook_ValidRequestWithoutSecret;
var
  aResult: TVKWebhookResult;
begin
  aResult := HandleVKWebhook(
    MakeWebhookJSON('message_new', '{"message":{"text":"hi","peer_id":1}}'),
    fBot,
    'code',
    '' // No secret
  );
  
  CheckEquals(200, aResult.StatusCode, 'Request without secret validation should succeed');
end;

procedure TVKWebhookHelperTests.TestHandleVKWebhook_ValidRequestWithMatchingSecret;
var
  aResult: TVKWebhookResult;
begin
  aResult := HandleVKWebhook(
    MakeWebhookJSON('message_new', '{"message":{"text":"test","peer_id":1}}', 
      'my_secret'),
    fBot,
    'code',
    'my_secret'
  );
  
  CheckEquals(200, aResult.StatusCode, 'Matching secret should succeed');
  CheckEquals('ok', aResult.ResponseText);
end;

procedure TVKWebhookHelperTests.TestHandleVKWebhook_RejectWrongSecret;
var
  aResult: TVKWebhookResult;
begin
  aResult := HandleVKWebhook(
    MakeWebhookJSON('message_new', '{"message":{}}', 'wrong_secret'),
    fBot,
    'code',
    'correct_secret'
  );
  
  CheckEquals(403, aResult.StatusCode, 'Wrong secret should return 403');
  CheckEquals('Forbidden', aResult.ResponseText);
end;

{ --- Error handling tests --- }

procedure TVKWebhookHelperTests.TestHandleVKWebhook_InvalidJSON;
var
  aResult: TVKWebhookResult;
begin
  aResult := HandleVKWebhook(
    'this is not valid json {{{',
    fBot,
    'code'
  );
  
  CheckEquals(400, aResult.StatusCode, 'Invalid JSON should return 400');
  CheckEquals('Bad Request', aResult.ResponseText);
end;

procedure TVKWebhookHelperTests.TestHandleVKWebhook_EmptyRequestBody;
var
  aResult: TVKWebhookResult;
begin
  aResult := HandleVKWebhook('', fBot, 'code');
  
  CheckEquals(400, aResult.StatusCode, 'Empty body should return 400');
end;

procedure TVKWebhookHelperTests.TestHandleVKWebhook_MissingTypeField;
var
  aResult: TVKWebhookResult;
begin
  aResult := HandleVKWebhook(
    '{"object":{"data":"test"}}', // No "type" field
    fBot,
    'code'
  );
  
  CheckEquals(200, aResult.StatusCode, 
    'Missing type should still return OK (unknown event)');
end;

procedure TVKWebhookHelperTests.TestHandleVKWebhook_MissingObjectField;
var
  aResult: TVKWebhookResult;
begin
  aResult := HandleVKWebhook(
    '{"type":"message_new"}', // No "object" field
    fBot,
    'code'
  );
  
  CheckEquals(200, aResult.StatusCode, 
    'Missing object field should not crash, just skip processing');
end;

{ --- Integration with bot tests --- }

procedure TVKWebhookHelperTests.TestHandleVKWebhook_CommandExecution;
var
  aResult: TVKWebhookResult;
  aRequestBody: string;
begin
  fBot.CommandHandlers['start']:=@HandleStartCommand;
  
  aRequestBody := MakeWebhookJSON('message_new',
    '{"message":{"text":"/start","peer_id":111,"from_id":222}}');
  
  fBot.MockClient.ClearCalls;
  aResult := HandleVKWebhook(aRequestBody, fBot, 'code');
  
  CheckEquals(200, aResult.StatusCode);
  CheckTrue(fCommandExecuted, 'Command handler should execute');
  CheckTrue(fBot.MockClient.WasCalled('messages.send'), 
    'Command should trigger message send');
end;

procedure TVKWebhookHelperTests.TestHandleVKWebhook_MessageHandlerExecution;
var
  aResult: TVKWebhookResult;
begin
  fBot.AddMessageHandler(@HandleMessage);
  
  aResult := HandleVKWebhook(
    MakeWebhookJSON('message_new',
      '{"message":{"text":"Regular message","peer_id":555}}'),
    fBot,
    'code'
  );
  
  CheckTrue(fHandlerCalled, 'Message handler should be called');
  CheckEquals('Regular message', fMessageText);
end;

procedure TVKWebhookHelperTests.TestHandleVKWebhook_MultipleConsecutiveCalls;
var
  aResult1, aResult2, aResult3: TVKWebhookResult;
begin
  fBot.AddMessageHandler(@HandleMessage);
  
  // First call
  aResult1 := HandleVKWebhook(
    MakeWebhookJSON('message_new', '{"message":{"text":"First","peer_id":1}}'),
    fBot, 'code');
  CheckEquals('First', fMessageText);
  
  // Second call
  aResult2 := HandleVKWebhook(
    MakeWebhookJSON('message_new', '{"message":{"text":"Second","peer_id":2}}'),
    fBot, 'code');
  CheckEquals('Second', fMessageText);
  
  // Confirmation call
  aResult3 := HandleVKWebhook('{"type":"confirmation"}', fBot, 'my_code');
  
  CheckEquals(200, aResult1.StatusCode);
  CheckEquals(200, aResult2.StatusCode);
  CheckEquals('my_code', aResult3.ResponseText);
end;

{ --- Response structure tests --- }

procedure TVKWebhookHelperTests.TestHandleVKWebhook_ResponseStructure;
var
  aResult: TVKWebhookResult;
begin
  aResult := HandleVKWebhook(
    MakeWebhookJSON('message_new', '{"message":{"text":"test","peer_id":1}}'),
    fBot,
    'code'
  );
  
  // Check that result has all required fields
  CheckTrue(aResult.StatusCode > 0, 'StatusCode should be set');
  CheckTrue(aResult.ResponseText <> '', 'ResponseText should be set');
  CheckEquals('ok', aResult.ResponseText, 'Default response should be "ok"');
end;

procedure TVKWebhookHelperTests.TestHandleVKWebhook_HTTPStatusCodes;
var
  aResult: TVKWebhookResult;
begin
  // Success case
  aResult := HandleVKWebhook(
    MakeWebhookJSON('message_new', '{"message":{}}'),
    fBot, 'code');
  CheckEquals(200, aResult.StatusCode);
  
  // Bad request
  aResult := HandleVKWebhook('invalid json', fBot, 'code');
  CheckEquals(400, aResult.StatusCode);
  
  // Forbidden (wrong secret)
  aResult := HandleVKWebhook(
    MakeWebhookJSON('message_new', '{"message":{}}', 'wrong'),
    fBot, 'code', 'correct');
  CheckEquals(403, aResult.StatusCode);
  
  // Confirmation
  aResult := HandleVKWebhook('{"type":"confirmation"}', fBot, 'code');
  CheckEquals(200, aResult.StatusCode);
end;

initialization
  RegisterTest(TVKWebhookHelperTests);

end.
