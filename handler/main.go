package main

import (
	"context"
	"fmt"
	"log"
	"os"
	"slices"

	"github.com/aws/aws-lambda-go/events"
	"github.com/aws/aws-lambda-go/lambda"
	"github.com/aws/aws-sdk-go-v2/config"
	"github.com/aws/aws-sdk-go-v2/service/ec2"
	"github.com/aws/aws-sdk-go-v2/service/ecs"
	"github.com/aws/aws-sdk-go-v2/service/ecs/types"
	"github.com/mcstatus-io/mcutil/v4/status"
)

type ResponseBody struct {
	Status     Status `json:"status"`
	Motd       string `json:"motd,omitempty"`
	Players    *int64 `json:"players,omitempty"`
	MaxPlayers *int64 `json:"max_players,omitempty"`
	Url        string `json:"url,omitempty"`
	Icon       string `json:"icon,omitempty"`
}

type Status string

const (
	Paused   Status = "paused"
	Creating Status = "creating"
	Starting Status = "starting"
	Running  Status = "running"
	Pausing  Status = "pausing"
)

var (
	ecsClient *ecs.Client
	ec2Client *ec2.Client
)

func env(key string) string {
	value, success := os.LookupEnv(key)
	if !success || value == "" {
		panic("no env " + key)
	}
	return value
}

func init() {
	cfg, err := config.LoadDefaultConfig(context.TODO())
	if err != nil {
		log.Fatalf("unable to load SDK config, %v", err)
	}

	ecsClient = ecs.NewFromConfig(cfg)
	ec2Client = ec2.NewFromConfig(cfg)
}

func handler(ctx context.Context, event events.APIGatewayV2HTTPRequest) (ResponseBody, error) {
	switch event.RequestContext.HTTP.Method {
	case "GET":
		log.Printf("handling GET")
		return get(ctx)

	case "POST":
		log.Printf("handling POST")
		return post(ctx)

	default:
		return CreateErrorResponse(fmt.Sprintf("invalid http method %v", event.RequestContext.HTTP.Method))
	}
}

func runTask(ctx context.Context) error {
	res1, err := getTask(ctx)

	if err != nil {
		return err
	}

	if res1 != nil {
		return fmt.Errorf("task is still running")
	}

	res, err := ecsClient.RunTask(ctx, &ecs.RunTaskInput{
		Cluster:              new(env("CLUSTER_ID")),
		TaskDefinition:       new(env("TASK_DEFINITION_ID")),
		Count:                new(int32(1)),
		EnableECSManagedTags: true,
		PlatformVersion:      new("LATEST"),
		LaunchType:           types.LaunchTypeFargate,
		NetworkConfiguration: &types.NetworkConfiguration{
			AwsvpcConfiguration: &types.AwsVpcConfiguration{
				Subnets:        []string{env("SUBNET_ID")},
				AssignPublicIp: types.AssignPublicIpEnabled,
				SecurityGroups: []string{env("SECURITY_GROUP_ID")},
			},
		},
		EnableExecuteCommand: false,
	})
	log.Printf("runtask failures: %v", res.Failures)
	log.Printf("runtask tasks: %v", res.Tasks)

	return err
}

func post(ctx context.Context) (ResponseBody, error) {

	err := runTask(ctx)

	if err != nil {
		return CreateErrorResponse(err.Error())
	}

	return ResponseBody{Status: Starting}, nil
}

func getTask(ctx context.Context) (*types.Task, error) {
	res1, err := ecsClient.ListTasks(ctx, &ecs.ListTasksInput{
		Cluster: new(env("CLUSTER_ID")),
	})

	if err != nil {
		return nil, err
	}

	if len(res1.TaskArns) == 0 {
		return nil, nil
	}

	if len(res1.TaskArns) >= 2 {
		log.Println(">1 tasks")
	}

	res2, err := ecsClient.DescribeTasks(ctx, &ecs.DescribeTasksInput{
		Tasks:   []string{res1.TaskArns[0]},
		Cluster: new(env("CLUSTER_ID")),
	})

	if err != nil {
		return nil, err
	}

	if len(res2.Tasks) == 0 {
		return nil, fmt.Errorf("DescribeTasks: no tasks found")
	}

	if *res2.Tasks[0].LastStatus == "STOPPED" {
		return nil, nil
	}

	return &res2.Tasks[0], nil
}

func getEni(ctx context.Context) (*string, error) {
	task, err := getTask(ctx)
	if err != nil {
		return nil, err
	}
	if task == nil {
		log.Printf("task not found while getting eni")
		return nil, nil
	}
	if len(task.Attachments) == 0 {
		return nil, fmt.Errorf("network adapter not found while getting eni")
	}
	if len(task.Attachments) >= 2 {
		log.Printf(">1 attachment")
	}
	i := slices.IndexFunc(
		task.Attachments[0].Details,
		func(kv types.KeyValuePair) bool { return *kv.Name == "networkInterfaceId" },
	)
	if i == -1 {
		return nil, fmt.Errorf("networkInterfaceId not found while getting eni")
	}
	return task.Attachments[0].Details[i].Value, nil

}

func getMcStatus(ctx context.Context, address string) (*ResponseBody, error) {
	ctx2, cancel := context.WithCancel(ctx)
	defer cancel()

	mc, err := status.Modern(ctx2, address, 25565)
	if err != nil {
		log.Printf("minecraft err: %v", err)
		return nil, err
	}

	log.Printf("minecraft status: %v", mc)
	ret := ResponseBody{
		Status:     Running,
		Motd:       mc.MOTD.Raw,
		Players:    mc.Players.Online,
		MaxPlayers: mc.Players.Max,
		Url:        address,
	}

	if mc.Favicon != nil {
		ret.Icon = *mc.Favicon
	}

	return &ret, nil
}

func getIpAddress(ctx context.Context, task types.Task) (*string, error) {
	eni, err := getEni(ctx)
	if len(task.Attachments) == 0 {
		return nil, fmt.Errorf("network adapter not found while getting eni")
	}
	if len(task.Attachments) >= 2 {
		log.Printf(">1 attachment")
	}
	i := slices.IndexFunc(
		task.Attachments[0].Details,
		func(kv types.KeyValuePair) bool { return *kv.Name == "networkInterfaceId" },
	)
	if i == -1 {
		return nil, fmt.Errorf("networkInterfaceId not found while getting eni")
	}

	res, err := ec2Client.DescribeNetworkInterfaces(ctx, &ec2.DescribeNetworkInterfacesInput{
		NetworkInterfaceIds: []string{*eni},
	})
	if err != nil {
		return nil, err
	}

	return res.NetworkInterfaces[0].Association.PublicIp, nil
}

func get(ctx context.Context) (ResponseBody, error) {
	task, err := getTask(ctx)

	if err != nil {
		return CreateErrorResponse(err.Error())
	}
	if task == nil {
		return ResponseBody{Status: Paused}, nil
	}
	switch *task.LastStatus {
	case "PROVISIONING", "PENDING", "ACTIVATING":
		return ResponseBody{Status: Creating}, nil
	case "DEACTIVATING", "STOPPING", "DEPROVISIONING":
		return ResponseBody{Status: Pausing}, nil
	}

	address, err := getIpAddress(ctx, *task)
	if err != nil {
		return CreateErrorResponse(err.Error())
	}

	mc_status, err := getMcStatus(ctx, *address)
	if err != nil {
		log.Printf("error getting status: %v", err)
		return ResponseBody{Status: Starting}, nil
	}

	return *mc_status, nil
}

func CreateErrorResponse(s string) (ResponseBody, error) {
	log.Printf("error: %s", s)
	return ResponseBody{}, fmt.Errorf("%s", s)
}

func main() {
	lambda.Start(handler)
}
