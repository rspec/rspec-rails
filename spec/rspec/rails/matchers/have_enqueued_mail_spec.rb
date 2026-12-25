require "rspec/rails/feature_check"

if RSpec::Rails::FeatureCheck.has_active_job?
  require "action_mailer"
  require "rspec/rails/matchers/have_enqueued_mail"

  class GlobalIDArgument
    include GlobalID::Identification
    def id; 1; end
    def to_global_id(options = {}); super(options.merge(app: 'rspec-rails')); end
  end

  class TestMailer < ActionMailer::Base
    def test_email; end
    def email_with_args(arg1, arg2); end
    def email_with_optional_args(required_arg, optional_arg = nil); end
  end

  class AnotherTestMailer < ActionMailer::Base
    def test_email; end
  end

  class NonMailerJob < ActiveJob::Base
    def perform; end
  end

  class UnifiedMailer < ActionMailer::Base
    self.delivery_job = ActionMailer::MailDeliveryJob

    def test_email; end
    def email_with_args(arg1, arg2); end
    def email_with_kwargs(record:, flag: false); end
    def email_with_args_and_kwargs(arg1, record:); end
  end

  class DeliveryJobSubClass < ActionMailer::MailDeliveryJob
  end

  class UnifiedMailerWithDeliveryJobSubClass < ActionMailer::Base
    self.delivery_job = DeliveryJobSubClass

    def test_email; end
  end
end

RSpec.describe "HaveEnqueuedMail matchers", skip: !RSpec::Rails::FeatureCheck.has_active_job? do
  before do
    ActiveJob::Base.queue_adapter = :test
  end

  around do |example|
    original_logger = ActiveJob::Base.logger
    ActiveJob::Base.logger = Logger.new(nil) # Silence messages "[ActiveJob] Enqueued ...".
    example.run
    ActiveJob::Base.logger = original_logger
  end

  around do |example|
    original_value = RSpec::Mocks.configuration.verify_partial_doubles?
    example.run
  ensure
    RSpec::Mocks.configuration.verify_partial_doubles = original_value
  end

  describe "have_enqueued_mail" do
    it "passes when a mailer method is called with deliver_later" do
      expect {
        TestMailer.test_email.deliver_later
      }.to have_enqueued_mail(TestMailer, :test_email)
    end

    it "passes when using the have_enqueued_email alias" do
      expect {
        TestMailer.test_email.deliver_later
      }.to have_enqueued_email(TestMailer, :test_email)
    end

    it "passes when using the enqueue_mail alias" do
      expect {
        TestMailer.test_email.deliver_later
      }.to enqueue_mail(TestMailer, :test_email)
    end

    it "passes when using the enqueue_email alias" do
      expect {
        TestMailer.test_email.deliver_later
      }.to enqueue_email(TestMailer, :test_email)
    end

    it "passes when negated" do
      expect { }.not_to have_enqueued_mail(TestMailer, :test_email)
    end

    it "passes when given 0 arguments" do
      expect {
        TestMailer.test_email.deliver_later
      }.to have_enqueued_email
    end

    it "passes when negated with 0 arguments" do
      expect { }.not_to have_enqueued_email
    end

    it "passes when negated with 0 arguments and a non-mailer job is enqueued" do
      expect { NonMailerJob.perform_later }.not_to have_enqueued_email
    end

    it "passes when only given mailer argument" do
      expect {
        TestMailer.test_email.deliver_later
      }.to have_enqueued_email(TestMailer)
    end

    it "passes when negated with only mailer arguments" do
      expect { }.not_to have_enqueued_email(TestMailer)
    end

    it "ensure that the right mailer is enqueued" do
      expect {
        expect {
          AnotherTestMailer.test_email.deliver_later
        }.to have_enqueued_mail(TestMailer)
      }.to fail_with(/expected to enqueue TestMailer exactly 1 time but enqueued 0/)
    end

    it "counts only emails enqueued in the block" do
      TestMailer.test_email.deliver_later

      expect {
        TestMailer.test_email.deliver_later
      }.to have_enqueued_mail(TestMailer, :test_email).once
    end

    it "fails when too many emails are enqueued" do
      expect {
        expect {
          TestMailer.test_email.deliver_later
          TestMailer.test_email.deliver_later
        }.to have_enqueued_mail(TestMailer, :test_email).exactly(1)
      }.to fail_with(/expected to enqueue TestMailer.test_email exactly 1 time/)
    end

    it "matches based on mailer class and method name" do
      expect {
        TestMailer.test_email.deliver_later
        TestMailer.email_with_args(1, 2).deliver_later
      }.to have_enqueued_mail(TestMailer, :test_email).once
    end

    it "passes with multiple emails" do
      expect {
        TestMailer.test_email.deliver_later
        TestMailer.email_with_args(1, 2).deliver_later
      }.to have_enqueued_mail(TestMailer, :test_email).and have_enqueued_mail(TestMailer, :email_with_args)
    end

    it 'fails when negated and mail is enqueued' do
      expect {
        expect {
          TestMailer.test_email.deliver_later
        }.not_to have_enqueued_mail(TestMailer, :test_email)
      }.to fail_with(/expected not to enqueue TestMailer.test_email at least 1 time but enqueued 1/)
    end

    it "passes with :once count" do
      expect {
        TestMailer.test_email.deliver_later
      }.to have_enqueued_mail(TestMailer, :test_email).once
    end

    it "passes with :twice count" do
      expect {
        TestMailer.test_email.deliver_later
        TestMailer.test_email.deliver_later
      }.to have_enqueued_mail(TestMailer, :test_email).twice
    end

    it "passes with :thrice count" do
      expect {
        TestMailer.test_email.deliver_later
        TestMailer.test_email.deliver_later
        TestMailer.test_email.deliver_later
      }.to have_enqueued_mail(TestMailer, :test_email).thrice
    end

    it "passes with at_least when enqueued emails are over the limit" do
      expect {
        TestMailer.test_email.deliver_later
        TestMailer.test_email.deliver_later
      }.to have_enqueued_mail(TestMailer, :test_email).at_least(:once)
    end

    it "passes with at_most when enqueued emails are under the limit" do
      expect {
        TestMailer.test_email.deliver_later
      }.to have_enqueued_mail(TestMailer, :test_email).at_most(:twice)
    end

    it "generates a failure message when given 0 argument" do
      expect {
        expect { }.to have_enqueued_mail.at_least(:once)
      }.to fail_with(/expected to enqueue ActionMailer::Base at least 1 time but enqueued 0/)
    end

    it "generates a failure message when given only mailer argument" do
      expect {
        expect { }.to have_enqueued_mail(TestMailer).at_least(:once)
      }.to fail_with(/expected to enqueue TestMailer at least 1 time but enqueued 0/)
    end

    it "generates a failure message with at least hint" do
      expect {
        expect { }.to have_enqueued_mail(TestMailer, :test_email).at_least(:once)
      }.to fail_with(/expected to enqueue TestMailer.test_email at least 1 time but enqueued 0/)
    end

    it "generates a failure message with at most hint" do
      expect {
        expect {
          TestMailer.test_email.deliver_later
          TestMailer.test_email.deliver_later
        }.to have_enqueued_mail(TestMailer, :test_email).at_most(:once)
      }.to fail_with(/expected to enqueue TestMailer.test_email at most 1 time but enqueued 2/)
    end

    it "passes for mailer methods that accept arguments when the provided argument matcher is not used" do
      expect {
        TestMailer.email_with_args(1, 2).deliver_later
      }.to have_enqueued_mail(TestMailer, :email_with_args)
    end

    it "passes for mailer methods with default arguments" do
      expect {
        TestMailer.email_with_optional_args('required').deliver_later
      }.to have_enqueued_mail(TestMailer, :email_with_optional_args)

      expect {
        TestMailer.email_with_optional_args('required').deliver_later
      }.to have_enqueued_mail(TestMailer, :email_with_optional_args).with('required')

      expect {
        TestMailer.email_with_optional_args('required', 'optional').deliver_later
      }.to have_enqueued_mail(TestMailer, :email_with_optional_args).with('required', 'optional')
    end

    it "passes with provided argument matchers" do
      expect {
        TestMailer.email_with_args(1, 2).deliver_later
      }.to have_enqueued_mail(TestMailer, :email_with_args).with(1, 2)

      expect {
        TestMailer.email_with_args(1, 2).deliver_later
      }.not_to have_enqueued_mail(TestMailer, :email_with_args).with(3, 4)
    end

    describe "verifying the arguments passed match the mailer's signature" do
      it "fails if there is a mismatch" do
        expect {
          expect {
            TestMailer.email_with_args(1).deliver_later
          }.to have_enqueued_mail(TestMailer, :email_with_args).with(1)
        }.to fail_with(/Incorrect arguments passed to TestMailer: Wrong number of arguments/)
      end

      it "passes if an argument is equal to the mailer or the mailer method name" do
        expect {
          TestMailer.email_with_args('TestMailer', 'email_with_args').deliver_later
        }.to have_enqueued_mail(TestMailer, :email_with_args).with('TestMailer', 'email_with_args')
      end

      context "with partial double verification disabled" do
        before do
          RSpec::Mocks.configuration.verify_partial_doubles = false
        end

        it "skips signature checks" do
          expect { TestMailer.email_with_args(1).deliver_later }
            .to have_enqueued_mail(TestMailer, :email_with_args).with(1)
        end
      end

      context "when partial double verification is temporarily suspended" do
        it "skips signature checks" do
          without_partial_double_verification {
            expect {
              TestMailer.email_with_args(1).deliver_later
            }.to have_enqueued_mail(TestMailer, :email_with_args).with(1)
          }
        end
      end
    end

    it "generates a failure message" do
      expect {
        expect { }.to have_enqueued_email(TestMailer, :test_email)
      }.to fail_with(/expected to enqueue TestMailer.test_email/)
    end

    it "generates a failure message with arguments" do
      expect {
        expect { }.to have_enqueued_email(TestMailer, :email_with_args).with(1, 2)
      }.to fail_with(/expected to enqueue TestMailer.email_with_args exactly 1 time with \[1, 2\], but enqueued 0/)
    end

    it "passes when deliver_later is called with a wait_until argument" do
      send_time = Date.tomorrow.noon

      expect {
        TestMailer.test_email.deliver_later(wait_until: send_time)
      }.to have_enqueued_email(TestMailer, :test_email).at(send_time)
    end

    it "generates a failure message with at" do
      send_time = Date.tomorrow.noon

      expect {
        expect {
          TestMailer.test_email.deliver_later(wait_until: send_time + 1)
        }.to have_enqueued_email(TestMailer, :test_email).at(send_time)
      }.to fail_with(/expected to enqueue TestMailer.test_email exactly 1 time at #{send_time.strftime('%F %T')}/)
    end

    it "accepts composable matchers as an at date" do
      future = 1.minute.from_now
      slightly_earlier = 58.seconds.from_now

      expect {
        TestMailer.test_email.deliver_later(wait_until: slightly_earlier)
      }.to have_enqueued_email(TestMailer, :test_email).at(a_value_within(5.seconds).of(future))
    end

    it "passes when deliver_later is called with a queue argument" do
      expect {
        TestMailer.test_email.deliver_later(queue: 'urgent_mail')
      }.to have_enqueued_email(TestMailer, :test_email).on_queue('urgent_mail')
    end

    it "generates a failure message with on_queue" do
      expect {
        expect {
          TestMailer.test_email.deliver_later(queue: 'not_urgent_mail')
        }.to have_enqueued_email(TestMailer, :test_email).on_queue('urgent_mail')
      }.to fail_with(/expected to enqueue TestMailer.test_email exactly 1 time on queue urgent_mail/)
    end

    it "generates a failure message with unmatching enqueued mail jobs" do
      send_time = Date.tomorrow.noon
      queue = 'urgent_mail'

      message = "expected to enqueue TestMailer.email_with_args exactly 1 time with [1, 2], but enqueued 0" \
                "\nQueued deliveries:" \
                "\n  TestMailer.test_email" \
                "\n  TestMailer.email_with_args with [3, 4], on queue #{queue}, at #{send_time}"

      expect {
        expect {
          NonMailerJob.perform_later
          TestMailer.test_email.deliver_later
          TestMailer.email_with_args(3, 4).deliver_later(wait_until: send_time, queue: queue)
        }.to have_enqueued_email(TestMailer, :email_with_args).with(1, 2)
      }.to fail_with(message)
    end

    it "throws descriptive error when no test adapter set" do
      queue_adapter = ActiveJob::Base.queue_adapter
      ActiveJob::Base.queue_adapter = :inline

      expect {
        expect { TestMailer.test_email.deliver_later }.to have_enqueued_mail(TestMailer, :test_email)
      }.to raise_error("To use HaveEnqueuedMail matcher set `ActiveJob::Base.queue_adapter = :test`")

      ActiveJob::Base.queue_adapter = queue_adapter
    end

    it "fails with with block with incorrect data" do
      expect {
        expect {
          TestMailer.email_with_args('asdf', 'zxcv').deliver_later
        }.to have_enqueued_mail(TestMailer, :email_with_args).with { |first_arg, _second_arg|
          expect(first_arg).to eq("zxcv")
        }
      }.to raise_error { |e|
        expect(e.message).to match(/expected: "zxcv"/)
        expect(e.message).to match(/got: "asdf"/)
      }
    end

    it "passes multiple arguments to with block" do
      expect {
        TestMailer.email_with_args('asdf', 'zxcv').deliver_later
      }.to have_enqueued_mail(TestMailer, :email_with_args).with { |first_arg, second_arg|
        expect(first_arg).to eq("asdf")
        expect(second_arg).to eq("zxcv")
      }
    end

    it "passes an argument equal to the mailer method name to with block" do
      expect {
        TestMailer.email_with_args('email_with_args', 2).deliver_later
      }.to have_enqueued_mail(TestMailer, :email_with_args).with { |arg1, arg2|
        expect(arg1).to eq('email_with_args')
        expect(arg2).to eq(2)
      }
    end

    it "only calls with block if other conditions are met" do
      noon = Date.tomorrow.noon
      midnight = Date.tomorrow.midnight

      expect {
        TestMailer.email_with_args('high', 'noon').deliver_later(wait_until: noon)
        TestMailer.email_with_args('midnight', 'rider').deliver_later(wait_until: midnight)
      }.to have_enqueued_mail(TestMailer, :email_with_args).at(noon).with { |first_arg, second_arg|
        expect(first_arg).to eq('high')
        expect(second_arg).to eq('noon')
      }
    end

    context 'mailer job is unified' do
      it "passes when mailer is parameterized" do
        expect {
          UnifiedMailer.with('foo' => 'bar').test_email.deliver_later
        }.to have_enqueued_mail(UnifiedMailer, :test_email)
      end

      it "passes when mixing parameterized and non-parameterized emails" do
        expect {
          UnifiedMailer.with('foo' => 'bar').test_email.deliver_later
          UnifiedMailer.email_with_args(1, 2).deliver_later
        }.to have_enqueued_mail(UnifiedMailer, :test_email).and have_enqueued_mail(UnifiedMailer, :email_with_args)
      end

      it "matches arguments when mailer has only args" do
        expect {
          UnifiedMailer.email_with_args(1, 2).deliver_later
        }.to have_enqueued_mail(UnifiedMailer, :email_with_args).with(1, 2)
      end

      it "passes with provided argument matchers" do
        expect {
          UnifiedMailer.with('foo' => 'bar').test_email.deliver_later
        }.to have_enqueued_mail(UnifiedMailer, :test_email).with(
          a_hash_including(params: { 'foo' => 'bar' })
        )

        expect {
          UnifiedMailer.with('foo' => 'bar').email_with_args(1, 2).deliver_later
        }.to have_enqueued_mail(UnifiedMailer, :email_with_args).with(
          a_hash_including(params: { 'foo' => 'bar' }, args: [1, 2])
        )
      end

      it "matches keyword arguments" do
        expect {
          UnifiedMailer.email_with_kwargs(record: 1).deliver_later
        }.to have_enqueued_mail(UnifiedMailer, :email_with_kwargs).with(record: 1)
      end

      it "fails when keyword arguments do not match" do
        actual_hash = RUBY_VERSION < "3.4" ? "{:record=>1}" : "{record: 1}"

        expect {
          expect {
            UnifiedMailer.email_with_kwargs(record: 1).deliver_later
          }.to have_enqueued_mail(UnifiedMailer, :email_with_kwargs).with(record: 2)
        }.to fail_with(
          a_string_including(
            "expected to enqueue UnifiedMailer.email_with_kwargs",
            "but enqueued 0",
            "Queued deliveries:",
            "UnifiedMailer.email_with_kwargs with [#{actual_hash}]"
          )
        )
      end

      it "matches positional and keyword arguments" do
        expect {
          UnifiedMailer.email_with_args_and_kwargs(1, record: 2).deliver_later
        }.to have_enqueued_mail(UnifiedMailer, :email_with_args_and_kwargs).with(1, record: 2)
      end

      it "matches keyword arguments of a parameterized mailer as the last of args" do
        expect {
          UnifiedMailer.with('foo' => 'bar').email_with_args_and_kwargs(1, record: 2).deliver_later
        }.to have_enqueued_mail(UnifiedMailer, :email_with_args_and_kwargs).with(
          a_hash_including(params: { 'foo' => 'bar' }, args: [1, { record: 2 }])
        )
      end

      it "fails if the keyword arguments do not match the mailer method's signature" do
        expect {
          expect {
            UnifiedMailer.email_with_kwargs(other: 1).deliver_later
          }.to have_enqueued_mail(UnifiedMailer, :email_with_kwargs).with(other: 1)
        }.to fail_with(/Incorrect arguments passed to UnifiedMailer/)
      end

      it "passes signature verification for keyword arguments of a parameterized mailer" do
        expect {
          UnifiedMailer.with('foo' => 'bar').email_with_kwargs(record: 1).deliver_later
        }.to have_enqueued_mail(UnifiedMailer, :email_with_kwargs)
      end

      context "when delivered in bulk", skip: !ActionMailer.respond_to?(:deliver_all_later) do
        it "matches arguments of a non-parameterized mailer" do
          expect {
            ActionMailer.deliver_all_later(UnifiedMailer.email_with_args(1, 2))
          }.to have_enqueued_mail(UnifiedMailer, :email_with_args).with(1, 2)
        end

        it "matches keyword arguments of a non-parameterized mailer" do
          expect {
            ActionMailer.deliver_all_later(UnifiedMailer.email_with_args_and_kwargs(1, record: 2))
          }.to have_enqueued_mail(UnifiedMailer, :email_with_args_and_kwargs).with(1, record: 2)
        end

        it "fails a negated expectation whose arguments match" do
          expect {
            expect {
              ActionMailer.deliver_all_later(UnifiedMailer.email_with_args(1, 2))
            }.not_to have_enqueued_mail(UnifiedMailer, :email_with_args).with(1, 2)
          }.to fail_with(/expected not to enqueue UnifiedMailer.email_with_args/)
        end

        it "matches params and arguments of a parameterized mailer" do
          expect {
            ActionMailer.deliver_all_later(UnifiedMailer.with('foo' => 'bar').email_with_args(1, 2))
          }.to have_enqueued_mail(UnifiedMailer, :email_with_args).with(
            a_hash_including(params: { 'foo' => 'bar' }, args: [1, 2])
          )
        end
      end

      it "passes when given a global id serialized argument" do
        expect {
          UnifiedMailer.with(inquiry: GlobalIDArgument.new).test_email.deliver_later
        }.to have_enqueued_email(UnifiedMailer, :test_email)
      end

      it "passes when using a mailer with `delivery_job` set to a sub class of `ActionMailer::DeliveryJob`" do
        expect {
          UnifiedMailerWithDeliveryJobSubClass.test_email.deliver_later
        }.to have_enqueued_mail(UnifiedMailerWithDeliveryJobSubClass, :test_email)
      end

      it "fails if the arguments do not match the mailer method's signature" do
        expect {
          expect {
            UnifiedMailer.with('foo' => 'bar').email_with_args(1).deliver_later
          }.to have_enqueued_mail(UnifiedMailer, :email_with_args).with(
            a_hash_including(params: { 'foo' => 'bar' }, args: [1])
          )
        }.to fail_with(/Incorrect arguments passed to UnifiedMailer: Wrong number of arguments/)
      end
    end
  end
end
